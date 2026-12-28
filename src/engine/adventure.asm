; Full restart keeps the user's sound/preferences and discards run data.
new_adventure:
    dec $01
    ldx #0
    jsr set_record
    inc $01
    jsr reset_progress
    jsr choose_tax
    lda #0
    sta shuffle_left
    lda #255
    sta last_track
    lda #0
    sta fitting
    sta fallen
    sta shield_clock
    sta stock_depth
    sta harm_band
    sta tip
    sta tip_rows
    sta recovery_phase
    sta ascending
    sta stair_cmd
    sta must_generate
    sta town_ready
    sta game_started
    sta walk_power
    sta a_play
    sta a_play+1
    sta rounds
    sta invincible
    sta player_flash
    sta swing_delay
    sta gold+1
    sta gold+2
    sta coarse_x
    sta coarse_y
    sta a_anchor
    sta a_target
    sta map_mx
    sta map_my
    sta map_vx
    sta map_vy
    sta queued_drinks
    sta a_transitions
    sta a_transitions+1
    sta a_frozen
    sta a_frozen+1
    sta shot_cursor
    sta hud_cursor
    sta fx_pending
    ldx #26
-
    sta pack,x
    sta levels,x
    dex
    bpl -
    ldx #5
-
    sta skill_delay,x
    dex
    bpl -
    lda #1
    sta depth
    sta a_cursor
    lda #HALF_SECOND
    sta mana_clock
    lda #20
    sta health
    sta gold
    lda #100
    sta mana
    lda #2
    sta potions
    sta potions+1
    jsr potion_digits
    jsr redraw_belt
    jsr clear_discovery
    jmp visit_town
clear_discovery:
    lda #0
    ldx #127
-
    sta map_known,x
    dex
    bpl -
    ; Clear only minimap pixels. Keep HUD frame and neighboring digits.
    ldx #31
-
    stx g_tmp
    lda bitmap_row_lo+4,x
    clc
    adc #16
    sta dstptr
    lda bitmap_row_hi+4,x
    adc #1
    sta dstptr+1
    lda #0
!for i,0,3 { ldy #8*i : sta (dstptr),y }
    ldx g_tmp
    dex
    bpl -
    rts
visit_town:
    jsr town_theme
    jsr prepare_shop
open_counter:
    lda #6
    jmp panel_open

; The generator has populated the destination. Position the camera at
; the arrival stair before revealing the first slice of the new map.
enter_floor:
    lda #0
    sta generating
    sta a_target
    sta a_anchor
    sta a_prep_row
    sta coarse_x
    sta coarse_y
    lda ascending
    beq +
    lda #143                 ; bottom-right anchor (95,109)
    sta a_target
    sta a_anchor
    lda #95
    sta coarse_x
    lda #109
    sta coarse_y
+
    lda #0
    ldx #15
-
    sta shot_life,x
    sta pose_ring,x
    sta flash_ring,x
    dex
    bpl -
    lda #0
    sta stair_lock
    dec $01
    jsr remember_view
    inc $01
    jsr map_init
    jsr stamp_depth
    ldx #39
-
    lda title,x
    sta $4400,x
    dex
    bpl -
    jsr game_select
    lda #1
    sta town_ready
    lda #0
    jmp panel_open

; Held items stay in the source slot until a legal swap, sale or drop
; commits. Cancelling can never delete an item or create a duplicate.
select_item:
    lda held
    bne swapping
    lda pack,x
    beq select_return
    sta held
    stx origin
    and #15
    asl
    asl
    asl
    tax
    ldy #0
-
    lda ui_art,x
    sta held_sprite+13,y
    inx
    iny
    iny
    iny
    cpy #24
    bne -
    lda #$5c
    sta $43f8
    sta $47f8
    lda held
    jsr gear_color
    sta $d027
select_return:
    rts
swapping:
    cpx #11
    bcs +
    and #15
    cmp slot_type,x
    bne reject_item
+
    ldy origin
    lda pack,x
    beq +
    cpy #11
    bcs +
    and #15
    cmp slot_type,y
    bne reject_item
    lda pack,x
+
    sta pack,y
    lda levels,x
    pha
    lda levels,y
    sta levels,x
    pla
    sta levels,y
    lda held
    sta pack,x
commit_item:
    jsr release_item
    lda #128
    sta repaint
    rts
reject_item:
    jmp deny
gear_color:
    lsr
    lsr
    lsr
    lsr
    tax
    lda rarity_ink,x
    rts
!source "src/engine/return.asm"
!source "src/engine/balance.asm"
; The shop and title share a looping theme, independent of the dungeon
; playlist. Fitting a weapon or opening options never restarts the tune.
town_theme:
    lda #TOWN_SONG
    bne solo_theme
victory_theme:
    lda #WIN_SONG
solo_theme:
    sta song
    jsr reset_song
    ldx #0                    ; restore the pulse after either variant
    jsr set_instruments
    lda #11
    sta music_volume
    ldx music_on
    bne +
    lda #0
+
    jmp set_volume

; Clear held gates, remaining rest and the repeat count on transitions.
; Use CIA noise only here. Never advance the dungeon generator's seed.
reset_song:
    jsr sound_pause
    lda #0
    sta music_rest
    lda #1
    sta music_clock
    lda #4
    sta music_loops
    lda #255
    sta music_index
    rts
dungeon_score:
    lda depth
    cmp #DEPTH_COUNT
    bne +
    lda #BATTLE_SONG
    bne solo_theme
+
    jsr reset_song
    jmp next_song

; F5 and an in-game load both start at the shop. On descent the
; generator reconstructs the saved floor from the seed and history.
restore_boot:
    lda loaded
    bne +
    rts
+
    dec $01
    jsr unpack_game
    inc $01
    jsr choose_tax
    lda town_ready
    sta restore_seed
    lda #0
    sta town_ready
    lda depth
    sec
    sbc #1
    and #7
    sta room_style
    jsr potion_digits
    jsr scroll_digit
    jsr xp_meter
    jsr prepare_shop
    jsr stamp_depth
redraw_belt:
    jsr game_select
    ldx #5
-
    jsr skill_draw
    dex
    bpl -
    rts

    ; Keep the aiming code in the low part of the PRG, outside all ROM.
    !source "src/engine/walk-aim.asm"
adventure_end:
