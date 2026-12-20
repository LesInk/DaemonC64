; I is column 4 PB1. C shares PB4 with fire. ESC is RUN/STOP in
; VICE's symbolic keymap. Accept the C64 left arrow as well.
scan_panels:
    lda #$ef
    sta $dc00
    lda $dc01
    eor #255
    and #2
    sta panel_keys
    lda #$fb
    sta $dc00
    lda $dc01
    ora mouse_down
    eor #255
    and #16
    ldx #$ff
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
    lda $dc01
    eor #255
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
panel_keys: !byte 0
panel_last: !byte 0
c_sample: !byte 0
