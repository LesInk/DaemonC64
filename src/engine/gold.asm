; Gold is a little-endian unsigned 24-bit balance, saturated at $ffffff.
add_coin:
    lda #1
credit:
    clc
    adc gold
    sta gold
    bcc wallet_done
    inc gold+1
    bne wallet_done
    inc gold+2
    bne wallet_done
    lda #255
    sta gold
    sta gold+1
    sta gold+2
wallet_done:
    rts
; Convert a copy to packed decimal by doubling in each input bit.
; Interrupts restore P on RTI. No decimal arithmetic in gameplay.
print_gold:
    ldx #2
-
    lda gold,x
    sta $56,x
    dex
    bpl -
    lda #0
    ldx #3
-
    sta $59,x
    dex
    bpl -
    ldx #24
    sed
-
    asl $56
    rol $57
    rol $58
!for i,0,3 {
    lda $59+i
    adc $59+i
    sta $59+i
}
    dex
    bne -
    cld
    ldx #3
    ldy #23
-
    lda $59,x
    lsr
    lsr
    lsr
    lsr
    ora #48
    sta (dstptr),y
    iny
    lda $59,x
    and #15
    ora #48
    sta (dstptr),y
    iny
    dex
    bpl -
    ldy #23
-
    lda (dstptr),y
    cmp #48
    bne +
    lda #32
    sta (dstptr),y
    iny
    cpy #30
    bcc -
+
    rts
