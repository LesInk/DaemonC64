; Final tally and crossed weapons drawn with ordinary inventory glyphs.
; Reuse the character-sheet formatter for the actual 24-bit gold total.
trophy_row:
    cpx #9
    bne +
    lda char_level
    jsr two_digits
    stx win_text+74
    sta win_text+75
    ldx #9
+
    cpx #10
    bne +
    jsr print_gold
    ldx #7
-
    lda row_chars+23,x
    sta win_text+87,x
    lda #32
    sta row_chars+23,x
    dex
    bpl -
    ldx #10
+
    cpx #4
    bcc trophy_done
    cpx #6
    bcs trophy_done
    txa
    and #1
    asl
    clc
    adc #196
    ldy #4
    jsr trophy_pair
    clc
    adc #19
    ldy #26
trophy_pair:
    sta (dstptr),y
    clc
    adc #1
    iny
    sta (dstptr),y
    pha
    lda #14
    sta (map_a),y
    dey
    sta (map_a),y
    pla
trophy_done:
    rts
