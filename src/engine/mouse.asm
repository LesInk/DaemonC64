; 1351 proportional mode on control port 1. Coordinates are relative to
; the complete visible 320 by 200 screen, including both fixed bands.
mouse_x: !word 160
mouse_y: !byte 88
mouse_msb: !byte 0
mouse_pot: !byte 0,0
mouse_ready: !byte 0
mouse_right: !byte 0
mouse_down: !byte 0
mouse_click: !byte 0
mouse_target: !byte 0
mouse_cell_x: !byte 0
health: !byte 20
mana: !byte 100
mana_cost: !byte 5,8,12,16,18,24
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
    jsr orb_init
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

mouse_ui:
    jsr mouse_hit
    sta mouse_target
    lda action_keys
    and #16
    bne toggle_map
    lda mouse_click
    beq check_map
    ldx mouse_target
    cpx #9
    beq toggle_map
    lda map_mode
    bne check_map
    cpx #1
    bcc click_field
    cpx #7
    bcs click_field
    stx walk_cast
    bne check_map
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
    lda #3
change_map:
    sta map_mode
    lda #64
    sta c_ptr_bank1
    lda #0
    sta grid_fx_msb
    lda #0
    sta map_line
    sta grid_fx_enable
    sta walk_auto
check_map:
    lda map_mode
    ora a_mode
    bne mouse_no_cast
    lda mouse_down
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
last_right: !byte 0
in_field: !byte 0

mouse_hit:
    lda #0
    sta in_field
    lda mouse_y
    cmp #16
    bcc mouse_blank
    cmp #160
    bcc mouse_field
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
    lda mouse_right
    beq +
    cmp last_right
    beq +
    sty dest_x
    stx dest_y
    lda #1
    sta walk_auto
    lda #0
    sta walk_retry
+
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    lda (srcptr),y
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
    lda mouse_cell_x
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
    !byte 15,16,16,16,16,17,18,18,14,18,20,21,22,0,0
