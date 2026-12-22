; Carved posts and planks use the two spare panel glyphs. Paint over
; the margins after both halves so shop hit boxes stay on the same rows.
shop_frame:
    ldx ui_line
    beq shop_beam
    cpx #17
    beq shop_beam
    ldy #0
    jsr shop_post
    ldy #15
    jsr shop_post
    ldy #31
    jsr shop_post
    cpx #1
    beq shop_sign
    cpx #13
    bcc shop_gear
    cpx #16
    beq shop_sign
    lda #3
    cpx #13
    beq shop_label
    rts
shop_sign:
    lda #7
shop_label:
    ldy #14
-
    sta (map_a),y
    dey
    bne -
    rts
shop_gear:
    lda stock-2,x
    jsr gear_color
    ldy #12
    sta (map_a),y
    rts
shop_post:
    lda #64
    sta (dstptr),y
    lda #9
    sta (map_a),y
    rts
shop_beam:
    ldy #31
-
    lda #83
    sta (dstptr),y
    lda #9
    sta (map_a),y
    dey
    bpl -
    rts
