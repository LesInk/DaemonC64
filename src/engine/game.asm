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

; Use the final 52 bytes of the page already cleared by game_init.
; The hover scratch ends at $06cb. Keep the 27 pack levels together
; in save-file order and leave the $0700 power descriptions intact.
ground_hover = $06cb
levels = ground_hover+1
stock = levels+27
draft = stock+11
digits4 = draft+4
box_cells = digits4+4
    !if box_cells+4 > $0700 { !error "Campaign state overlaps power text" }
skill_max: !byte HALF_SECOND*2/5,16,24,HALF_SECOND*6,64,128
skill_shift: !byte 0,0,1,4,2,3
skill_damage: !byte 4,6,10,7,8,10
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
    ; new_adventure paints the belt after the campaign is reset.
    jmp sound_init

; Give the player time to focus VICE before monsters start attacking.
; Menus and hover text already work while waiting at the entrance.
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
    ; Usually neither key is down. Preserve Q then E order if both
    ; edges arrived together, even when one of the two drinks fails.
    lda action_keys
    and #$60
    beq drinks_done
    and #32
    beq +
    ldx #0
    jsr drink_potion
+
    lda action_keys
    and #64
    beq drinks_done
    ldx #1
    jsr drink_potion
drinks_done:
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

; HP and MP are consecutive pairs in all four tables.
drink_potion:
    lda potions,x
    beq drink_error
    lda health,x
    cmp max_hp,x
    bcs drink_error
    adc heal_size,x
    cmp max_hp,x
    bcc +
    lda max_hp,x
+
    sta health,x
    dec potions,x
    bpl potion_digits          ; remaining count is 0..3
drink_error:
    jmp deny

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

; One belt slot per frame. Six different timers run every simulation tick.
; The 16-pixel timer occupies two bitmap lines just above each box.
skill_draw:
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
    ; Only this routine paints a live button. A ready button with
    ; the right ink already has an empty bar. Cooldowns use $b0.
    lda #$f0
    cpx walk_power
    bne +
    lda #$70
+
    ldy belt_cell,x
    cmp HUD_SCREEN+40,y
    beq skill_done
    ldy #0
    sty belt_left
    sty belt_right
skill_paint:
    ; X stays on the selected skill. Use its screen column directly
    ; for the nine color cells and its bitmap offset for both timer rows.
    ldy belt_cell,x
!for row,1,3 {
!for col,0,2 {
    sta HUD_SCREEN+row*40+col,y
}
}
    ldy belt_col,x
    lda belt_left
    sta HUD_BITMAP+6,y
    sta HUD_BITMAP+7,y
    lda belt_right
    sta HUD_BITMAP+14,y
    sta HUD_BITMAP+15,y
skill_done:
    rts
belt_left: !byte 0
belt_right: !byte 0
belt_cell: !for i,0,5 { !byte 7+3*i }
belt_col:  !for i,0,5 { !byte 8*(7+3*i) }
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
