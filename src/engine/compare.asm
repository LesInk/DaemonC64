; The right gutter can fit a two-line reference beside the tooltip.
; EQ / 12 means level 12, in the equipped rarity color. For rings
; show the weaker of the two, or an empty slot if available.
compare_worn:
    ldx #10
-
    lda slot_type,x
    cmp item_type
    beq +
    dex
    bpl -
    rts
+
    cpx #3
    bne +
    lda pack+2
    cmp pack+3
    bcc prefer_first
    bne +
    lda levels+2
    cmp levels+3
    bcs +
prefer_first:
    dex
+
    lda #5
    sta $444d
    lda #17
    sta $444e
    lda pack,x
    beq compare_empty
    lda levels,x
    clc
    adc #1
    pha
    lda pack,x
    jsr gear_color
    sta compare_ink
    pla
    jsr two_digits
    stx $4475
    sta $4476
    lda compare_ink
    bne compare_color
compare_empty:
    lda #45
    sta $4475
    sta $4476
    lda #11
    bne compare_color
compare_ink: !byte 0
hide_worn:
    lda #0
compare_color:
    sta $d84d
    sta $d84e
    sta $d875
    sta $d876
    rts
