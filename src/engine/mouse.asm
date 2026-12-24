; 1351 proportional mode on control port 1. Coordinates are relative to
; the complete visible 320 by 200 screen, including both fixed bands.
mouse_x: !word 160
mouse_y: !byte 88
mouse_msb: !byte 0
mouse_pot: !byte 0,0
mouse_ready: !byte 0
mouse_right: !byte 0
right_previous: !byte 0
mouse_down: !byte 0
mouse_click: !byte 0
mouse_target: !byte 0
mouse_cell_x: !byte 0
health: !byte 20
mana: !byte 100
mana_cost: !byte 5,8,10,16,18,24
!if PAL { HALF_SECOND = 25 } else { HALF_SECOND = 30 }
mana_clock: !byte HALF_SECOND
mouse_init:
    lda #$40
    sta $dc00
    lda #$c0
    sta $dc02
    lda #$5f                       ; VIC bank 1, sprite data at $57c0
    sta $43f8
    sta $47f8
    rts

; The top IRQ publishes the hotspot once per frame. The middle and HUD
; IRQs leave the cursor pointer, enable bit and high X bit in place.
mouse_publish:
    lda mouse_x
    clc
    adc #17                        ; VIC X origin 24 less 7-pixel hotspot
    sta $d000
    lda mouse_x+1
    adc #0
    sta mouse_msb
    sta $d010
    lda mouse_y
    clc
    adc #43
    sta $d001
    lda #1
    sta $d015
    rts

; POT bits 1..6 are wrapping counters. Ignore a single noisy low bit.
; Extend the shortest difference to a signed byte before adding to X/Y.
mouse_delta:
    lda $d419,x
    and #$7e
    tay
    sec
    sbc mouse_pot,x
    and #$7f
    pha
    tya
    sta mouse_pot,x
    pla
    cmp #64
    bcc +
    ora #$80
+
    cmp #128
    ror
    rts

mouse_read:
    ; Buttons are read with no keyboard column selected. PB4 is left
    ; and PB0 is right. Only field casts auto-repeat.
    ; Release PA7 first. Leaving the paddle selector low would make
    ; key 1 look like the right button and SPACE look like a left click.
    lda #0
    sta $dc02
    lda $dc01
    eor #$ff
    pha
    lsr
    lda #0
    ror
    ldx mouse_right
    stx right_previous
    sta mouse_right
    pla
    and #16
    tax
    eor mouse_down
    stx mouse_down
    and mouse_down
    sta mouse_click
    ldx #0
    jsr mouse_delta
    ldy mouse_ready
    beq mouse_first
    ldy #0
    cmp #128
    bcc +
    dey
+
    clc
    adc mouse_x
    sta mouse_x
    tya
    adc mouse_x+1
    bmi mouse_left
    beq mouse_store
    ldy mouse_x
    cpy #64
    bcc mouse_store
    ldy #63
    sty mouse_x
    bcs mouse_store
mouse_left:
    lda #0
    sta mouse_x
mouse_store:
    sta mouse_x+1
    inx
    jsr mouse_delta
    ; Increasing POTY points up. The only negative results wrap to
    ; 225..255, while bottom overflow is limited to 200..231. Use the
    ; sign of the delta to disambiguate.
    sta g_tmp
    lda mouse_y
    sec
    sbc g_tmp
    cmp #200
    bcc mouse_store_y
    lda #0
    bit g_tmp
    bpl mouse_store_y
    lda #199
mouse_store_y:
    sta mouse_y
    rts
mouse_first:
    inc mouse_ready
    inx
    jmp mouse_delta

; Selection is independent of timers and mana. Repaint the old and new
; slots immediately, including before the player wakes the dungeon.
mouse_select:
    dex
    cpx walk_power
    beq select_done
    lda walk_power
    stx walk_power
    tax
    jsr skill_draw
    jmp game_select
select_done:
    rts

mouse_ui:
    ldx walk_pick
    beq +
    lda map_mode
    bne +
    jsr mouse_select
+
    lda #0
    sta walk_pick
    jsr mouse_hit
    sta mouse_target
    lda mouse_right
    beq +
    lda in_field
    beq +
    lda map_mode
    ora a_mode
    bne +
    sta mouse_fire
    lda mouse_target
    sec
    sbc #12
    cmp #3
    bcs +
    lda #7
    sta walk_cast
    jmp mouse_finish
+
    lda action_keys
    and #16
    bne toggle_map
    lda mouse_down
    bne +
    sta mouse_fire
+
    lda mouse_click
    bne +
    jmp check_map
+
    lda #0
    sta mouse_fire
    ldx mouse_target
    cpx #9
    beq toggle_map
    lda map_mode
    bne check_map
    lda in_field
    beq check_slot
    jsr shift_active
    bne click_shoot
    cpx #12
    bcc click_walk
    cpx #15
    bcs click_walk
click_shoot:
    lda #1
    sta mouse_fire
    lda #0
    sta walk_auto
    sta walk_retry
    jmp click_field
click_walk:
    lda mouse_cell_x
    sta dest_x
    lda mouse_cell_y
    sta dest_y
    lda #0
    sta walk_retry
    lda #1
    sta walk_auto
    jmp mouse_finish
check_slot:
    cpx #1
    bcc mouse_finish
    cpx #7
    bcs mouse_finish
    jsr mouse_select
    jmp mouse_finish
toggle_map:
    lda a_mode
    bne check_map
    lda map_mode
    beq open_map
    cmp #1
    bne check_map
    lda #2
    bne change_map
open_map:
    lda #4
change_map:
    sta map_mode
    jsr cancel_tip
    lda #0
    sta tip_rows
    sta grid_fx_msb
    sta hud_time
    sta mouse_fire
    sta map_line
    sta atlas_line
    sta grid_fx_enable
    sta walk_auto
check_map:
    lda map_mode
    ora a_mode
    bne mouse_no_cast
    lda mouse_fire
    beq mouse_finish
    lda in_field
    beq mouse_finish
click_field:
    lda in_field
    beq mouse_finish
    ldx walk_power
    inx
    stx walk_cast
    bne mouse_finish
mouse_no_cast:
    lda #0
    sta walk_cast
    sta walk_tap
mouse_finish:
    lda mouse_right
    sta last_right
    jmp hud_hover
mouse_fire: !byte 0
last_right: !byte 0
in_field: !byte 0

mouse_hit:
    lda #0
    sta in_field
    lda mouse_y
    cmp #16
    bcs +
    lda #0
    rts
+
    cmp #160
    bcs +
    jmp mouse_field
+
    ldx mouse_x+1
    bne mouse_map
    lda mouse_x
    cmp #56
    bcc mouse_red
    cmp #200
    bcs mouse_blue
    ldy mouse_y
    cpy #172
    bcc mouse_blank
    cpy #198
    bcs mouse_blank
    ldx #0
    sec
    sbc #56
-
    inx
    sec
    sbc #24
    bcs -
    cmp #254                       ; two-pixel gap after each 22px icon
    bcs mouse_blank
    txa
    rts
mouse_map:
    ; Only the 32x32 map pixels are clickable, excluding the HUD gutter.
    lda mouse_y
    cmp #164
    bcc mouse_blank
    cmp #196
    bcs mouse_blank
    lda mouse_x
    cmp #16
    bcc mouse_blank
    cmp #48
    bcs mouse_blank
    lda #9
    rts
mouse_red:
    ldx #7
    sec
    sbc #24
    jmp mouse_orb
mouse_blue:
    ldx #8
    sec
    sbc #240
mouse_orb:
    bcs +
    eor #255
    clc
    adc #1
+
    cmp #17
    bcs mouse_blank
    tay
    lda mouse_y
    sec
    sbc #182
    bcs +
    eor #255
    clc
    adc #1
+
    cmp orb_extent,y
    bcs mouse_blank
    txa
    rts
orb_extent: !byte 17,16,16,16,16,16,15,15,14,14,13,12,11,10,8,6,1
mouse_blank:
    lda #0
    rts

mouse_field:
    ; At fine scroll 7 the first visible world pixel is at screen X=31.
    lda mouse_x
    sec
    sbc #31
    tax
    lda mouse_x+1
    sbc #0
    bne mouse_blank
    lda map_mode
    bne mouse_blank
    stx aim_x
    lda mouse_y
    sec
    sbc #16
    sta aim_y
    lda #1
    sta aim_valid
    sta in_field
    ; Never identify a stale world tile during a moving camera sweep.
    lda a_mode
    bne mouse_blank
    lda aim_x
    lsr
    lsr
    lsr
    clc
    adc coarse_x
    sta mouse_cell_x
    tay
    lda aim_y
    lsr
    lsr
    lsr
    clc
    adc coarse_y
    tax
    stx mouse_cell_y
    lda mouse_right
    beq +
    ; Left click now chooses attack or movement. Right click cancels.
    lda #0
    sta walk_auto
    sta walk_retry
+
    jsr mouse_identify
    cmp #0
    bne mouse_resolved
    ; Preserve precise aim on walls, items and direct hits. For a near
    ; miss only, search one visible cardinal neighbor in each direction.
    ldy mouse_cell_x
    lda (srcptr),y
    beq assist_empty
    cmp #30
    beq assist_empty
    lda #0
mouse_resolved:
    rts
assist_empty:
    stx mouse_cell_y
    lda #3
    sta assist_index
assist_next:
    ldx assist_index
    lda mouse_cell_x
    clc
    adc assist_dx,x
    sta assist_x
    sec
    sbc coarse_x
    cmp #32
    bcs assist_skip
    lda mouse_cell_y
    clc
    adc assist_dy,x
    sta assist_y
    sec
    sbc coarse_y
    cmp #18
    bcs assist_skip
    ldx assist_y
    ldy assist_x
    jsr mouse_identify
    cmp #12
    bcc assist_skip
    cmp #15
    bcc assist_found
assist_skip:
    dec assist_index
    bpl assist_next
    lda #0
    rts
assist_found:
    ; Snap the shot and label, never the hardware cursor or walk target.
    pha
    lda assist_x
    sec
    sbc coarse_x
    asl
    asl
    asl
    ora #4
    sta aim_x
    lda assist_y
    sec
    sbc coarse_y
    asl
    asl
    asl
    ora #4
    sta aim_y
    pla
    rts
identify_x: !byte 0
mouse_cell_y: !byte 0
assist_index: !byte 0
assist_x: !byte 0
assist_y: !byte 0
assist_dx: !byte 1,-1,0,0
assist_dy: !byte 0,0,1,-1

mouse_identify:
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    sty identify_x
    lda (srcptr),y
    sta ground_hover
    bmi mouse_gear
    cmp #44
    bcc mouse_small
    cmp #FIRE_TILE
    bcc mouse_boss
    beq mouse_flame
    lda #28
    rts
mouse_flame:
    lda #27
    rts
mouse_boss:
    lda #14
    rts
mouse_gear:
    lda #26
    rts
mouse_small:
    cmp #41
    bcc +
    lda #15
    rts
+
    tay
    ; The knight and skeleton share their two lower tiles. Check the
    ; knight's actual rectangle before resolving the shared glyphs.
    cpy #4
    bcc mouse_kind
    cpy #6
    bcs mouse_kind
    txa
    sec
    sbc a_y
    cmp #2
    bcs mouse_kind
    lda identify_x
    sec
    sbc a_x
    cmp #2
    bcs mouse_kind
    ldy #2
mouse_kind:
    lda mouse_tiles,y
    rts
; Blank sword and dragon tiles are still inside their parent footprint.
mouse_tiles:
    !byte 0,0,11,11,13,13,12,13,13
    !byte 14,14,14,14,14,14,14,14
    !byte 15,0,0,0,0,17,0,0,14,0,20,21,22,0,0
    !byte 21,22,21,22,21,22,0,0,0
