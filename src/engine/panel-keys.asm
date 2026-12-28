; I is column 4 PB1. C shares PB4 with fire. ESC is RUN/STOP in
; VICE's symbolic keymap. Accept the C64 left arrow as well.
scan_panels:
    ; PB4 is grounded by fire. Keep the right Shift sample from just
    ; before a click. Left Shift is available directly in walk_keys.
    ldx #$ff
    lda mouse_down
    bne +
    lda #$bf
    sta $dc00
shift_sample:
    lda $dc01
shift_release:
    eor #255
    and #16
    beq shift_store
    ; A click can begin between mouse_read and shift_sample. Release
    ; all columns and check PB4 again. If still low, the mouse masks
    ; the key, so keep the last unambiguous Shift state for this click.
    stx $dc00
    bit $dc01
    beq +
shift_store:
    sta shift_right
+
    lda #$ef
    sta $dc00
    lda $dc01
    eor #255
    and #2
    sta panel_keys
    lda #$fb
    sta $dc00
character_sample:
    lda $dc01
character_release:
    ora mouse_down
    eor #255
    and #16
    stx $dc00
    and $dc01
    tax
    and c_sample
    stx c_sample
    lsr
    lsr
    lsr
    lsr
    ora panel_keys
    sta panel_keys
    lda #$7f
    sta $dc00
space_sample:
    lda $dc01
space_release:
    ora mouse_down             ; mask only PB4, leaving both menu keys intact
    eor #255
    tax
    ; SPACE is PA7/PB4. As with C and M, require two clean samples
    ; while mouse fire (also PB4) is released on either side.
    ldy #$ff
    sty $dc00
    and $dc01
    and #16
    tay
    and space_held
    sty space_held
    ora panel_keys
    sta panel_keys
    txa
    and #$82
    beq +
    lda #4
+
    ora panel_keys
    tax
    eor panel_last
    stx panel_last
    and panel_last
    sta panel_keys
    rts
c_sample: !byte 0
space_held: !byte 0
