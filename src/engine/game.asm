; Interactive game state. The $0400 BASIC screen is unused in VIC bank 1.
row_heads = $0400
actor_next = $0480
shot_life = $0580
shot_x = $0590
shot_y = $05a0
shot_fx = $05b0
shot_fy = $05c0
shot_vx = $05d0
shot_vy = $05e0
shot_type = $05f0
shot_art = $0600
shot_color = $0610
flash_ring = $0620
skill_delay = $0630
pose_ring = $0640
gold: !byte 0,0,0
potions: !byte 2,2
skill_max: !byte HALF_SECOND*2/5,16,24,HALF_SECOND*6,64,128
skill_shift: !byte 0,0,1,4,2,3
skill_damage: !byte 4,6,10,7,8,10
hud_cursor: !byte 0
invincible: !byte 0
shot_cursor: !byte 0
game_init:
    lda #0
    tax
-
    sta $0400,x
    sta $0500,x
    sta $0600,x
    inx
    bne -
    rts
init_hud:
    ldx #17
    lda #$30
-
    sta HUD_SCREEN+7,x
    dex
    bpl -
    ; The paused map assigns pixels to all 256 characters, including
    ; glyph zero. Keep the unused side columns black in every font.
    ; Run once before the raster loop. Spend a few more cycles here
    ; to avoid nineteen copies of the same pair of stores.
    lda #<($d800+40)
    sta dstptr
    lda #>($d800+40)
    sta dstptr+1
    ldx #19
clear_gutters:
    lda #0
    ldy #3
-
    sta (dstptr),y
    dey
    bpl -
    ldy #39
-
    sta (dstptr),y
    dey
    cpy #36
    bcs -
    clc
    lda dstptr
    adc #40
    sta dstptr
    bcc +
    inc dstptr+1
+
    dex
    bne clear_gutters
    jsr sound_init
    jsr game_select
    jsr potion_digits
    ldx #5
-
    txa
    pha
    jsr skill_draw
    pla
    tax
    dex
    bpl -
    rts

; Give the player time to focus VICE before monsters start attacking.
; Menus and hover text already work while waiting at the entrance.
game_started: !byte 0
game_ui:
    jsr mouse_ui
    lda map_mode
    beq +
    rts
+
    lda a_mode
    beq +
    lda action_keys
    and #$60
    ora queued_drinks
    sta queued_drinks
    rts
+
    lda action_keys
    ora queued_drinks
    sta action_keys
    lda #0
    sta queued_drinks
    lda game_started
    bne game_awake
    lda health
    beq game_awake
    ; A genuine step wakes the floor. Targeting, drinking, waiting and
    ; walking into a wall must not run AI, timers or a queued cast.
    lda #0
    sta mouse_fire
    sta walk_cast
    jmp game_present
game_awake:
    lda health
    bne game_live
    jsr orb_step
    jsr hud_hover
    lda #0
    sta grid_fx_enable
    lda action_keys
    and #2
    bne +
    rts
+
!if DEVELOPMENT = 0 {
    jmp defeat
} else {
    lda max_hp
    sta health
    lda #90
    sta invincible
    lda #5
    sta player_flash
    lda game_started
    beq game_quiet_return
    bne game_live
game_quiet_return:
    rts
}
game_live:
    jsr powers_tick
    jsr orb_step
    lda invincible
    beq +
    dec invincible
+
    dec mana_clock
    bne +
    lda regen_ticks
    sta mana_clock
    lda mana
    cmp max_mp
    bcs +
    inc mana
    lda power+4
    beq +
    ldy #1
    jsr restore_stat
+
    lda action_keys
    and #32
    beq +
    lda potions
    beq bad_health
    lda health
    cmp max_hp
    bcc use_health
bad_health:
    jsr deny
    jmp +
use_health:
    adc heal_size
    cmp max_hp
    bcc game_heal
    lda max_hp
game_heal:
    sta health
    dec potions
    jsr potion_digits
+
    lda action_keys
    and #64
    beq +
    lda potions+1
    beq bad_mana
    lda mana
    cmp max_mp
    bcc use_mana
bad_mana:
    jsr deny
    jmp +
use_mana:
    adc mana_size
    cmp max_mp
    bcc game_drink
    lda max_mp
game_drink:
    sta mana
    dec potions+1
    jsr potion_digits
+
    lda swing_delay
    beq +
    dec swing_delay
+
    ldx #5
-
    lda skill_delay,x
    beq +
    dec skill_delay,x
    bne +
    ; Prioritize the slot that just became ready over round-robin updates.
    stx hud_cursor
+
    dex
    bpl -
    ldx hud_cursor
    jsr skill_draw
    inc hud_cursor
    lda hud_cursor
    cmp #6
    bcc game_quiet
    lda #0
    sta hud_cursor
game_quiet:
    rts

; The knight's four saved tiles are the authoritative ground while covered.
; Removing a pickup here prevents a step or camera sweep from resurrecting it.
collect_items:
    lda #0
    sta on_stair
    lda #>A_SAVED
    sta collect_plane
    sta srcptr+1
    lda #0
    sta srcptr
    tay
collect_cell:
    lda (srcptr),y
    cmp #17
    beq +
    cmp #41
    bcc collect_bottle
    cmp #44
    bcs collect_bottle
+
    jsr coin_count
    ; The message routine borrows srcptr. Keep the current plane instead.
    lda collect_plane
    sta srcptr+1
    lda #0
    sta srcptr
    tay
    jmp collect_clear
collect_bottle:
    ldx #0
    cmp #22
    beq +
    inx
    cmp #27
    beq +
    jsr loot_check
    lda collect_plane
    sta srcptr+1
    lda #0
    sta srcptr
    ldy #0
    jmp collect_next
+
    lda potions,x
    cmp #4
    bcs collect_next
    inc potions,x
    jsr potion_digits
    ldy #0
collect_clear:
    dec $01
    jsr remember_one
    inc $01
    lda #0
    tay
    sta (srcptr),y
collect_next:
    inc srcptr+1
    lda srcptr+1
    sta collect_plane
    cmp #>(A_SAVED+$400)
    bcc collect_cell
    lda on_stair
    sta stair_lock
    rts
collect_plane: !byte >A_SAVED

; Row one, columns 5 and 32. Neither count shares a minimap border cell.
potion_digits:
    ldx potions
    lda digit_index,x
    tax
    ldy #0
-
    lda numbers,x
    sta HUD_BITMAP+320+5*8+2,y
    inx
    iny
    cpy #5
    bne -
    ldx potions+1
    lda digit_index,x
    tax
    ldy #0
-
    lda numbers,x
    sta HUD_BITMAP+320+32*8+2,y
    inx
    iny
    cpy #5
    bne -
    lda #$10
    sta HUD_SCREEN+40+5
    sta HUD_SCREEN+40+32
    rts
digit_index: !byte 0,5,10,15,20,25,30,35,40,45
numbers:
    !byte 56,40,40,40,56,16,48,16,16,56,56,8,56,32,56,56,8,56,8,56
    !byte 40,40,56,8,8,56,32,56,8,56,56,32,56,40,56,56,8,16,16,16
    !byte 56,40,56,40,56,56,40,56,8,56

game_select:
    lda walk_power
    ldx tip
    bne selected_icon
    ; The first eight columns of the hover record are the power name.
    tax
    lda hud_text_lo+1,x
    sta srcptr
    lda hud_text_hi+1,x
    sta srcptr+1
    ldy #0
-
    lda (srcptr),y
    sta $441d,y
    iny
    cpy #8
    bne -
selected_icon:
    ldx walk_power
    jmp skill_draw

; One belt slot per frame. Six different timers run every simulation tick.
; The 16-pixel timer occupies two bitmap lines just above each box.
skill_draw:
    stx belt_slot
    lda skill_delay,x
    beq skill_ready
    sec
    sbc #1
    ldy skill_shift,x
    beq +
-
    lsr
    dey
    bne -
+
    tay
    lda timer_left,y
    sta belt_left
    lda timer_right,y
    sta belt_right
    lda #$b0
    bne skill_paint
skill_ready:
    sta belt_left
    sta belt_right
    lda #$f0
    cpx walk_power
    bne skill_paint
    lda #$70
skill_paint:
    jsr skill_color
    ldx belt_slot
    lda belt_col,x
    tax
    lda belt_left
    sta HUD_BITMAP+6,x
    sta HUD_BITMAP+7,x
    lda belt_right
    sta HUD_BITMAP+14,x
    sta HUD_BITMAP+15,x
    rts
belt_left: !byte 0
belt_right: !byte 0
belt_slot: !byte 0
belt_col: !byte 56,80,104,128,152,176
timer_left: !byte 128,192,224,240,248,252,254,255,255,255,255,255,255,255,255,255
timer_right: !byte 0,0,0,0,0,0,0,0,128,192,224,240,248,252,254,255

; A slow moving band of highlights ripples through the liquid. Changing
; two color bytes per orb leaves the bitmap outline and level intact.
game_present:
    jsr map_position
    inc glint_clock
    lda glint_clock
    and #7
    bne +
    ldx glint
    lda #$20
    sta HUD_SCREEN+2,x
    sta HUD_SCREEN+3,x
    lda #$60
    sta HUD_SCREEN+29,x
    sta HUD_SCREEN+30,x
    txa
    sec
    sbc #40
    bcs game_swirl
    lda #160
game_swirl:
    tax
    stx glint
    lda #$80
    sta HUD_SCREEN+2,x
    sta HUD_SCREEN+3,x
    lda #$e0
    sta HUD_SCREEN+29,x
    sta HUD_SCREEN+30,x
+
    rts
glint: !byte 160
glint_clock: !byte 0

magnitude:
    cmp #128
    bcc +
    eor #255
    clc
    adc #1
+
    rts

; Player color wins over dirty-cell publication while taking a hit.
player_flash: !byte 0
player_tint:
    ldx player_flash
    beq tint_done
    jsr flash_harm
    lda #1
    cpx #6
    bcc +
    lda #2
+
    pha
    lda a_y
    sec
    sbc coarse_y
    tax
    lda screen_lo,x
    sta dstptr
    lda screen_hi,x
    clc
    adc #$94
    sta dstptr+1
    lda a_x
    sec
    sbc coarse_x
    tay
    dey
    pla
    sta (dstptr),y
    iny
    sta (dstptr),y
    pha
    tya
    clc
    adc #40
    tay
    pla
    sta (dstptr),y
    dey
    sta (dstptr),y
tint_done:
    rts

; The timer read must execute outside the bank it switches away.
sample_budget:
    inc $01
    lda start_timer+1
    sec
    sbc $dd05
    dec $01
    rts
