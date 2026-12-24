; The large map only exists while play is paused. Build two 128-cell
; scanlines per tick in the idle camera buffer. The world has exactly
; two impassable wall codes. Occupants can never cover either of them.
; Turn every other tile into a clear pixel, including decorative toes.
atlas_line: !byte 0
atlas_tick:
    jsr atlas_row
    jsr atlas_row
    lda atlas_line
    bpl atlas_return
    ldx #7
-
    lda $4800+124*8,x
    sta $6000,x
    lda depth
    cmp #DEPTH_COUNT
    beq +
    lda $4800+125*8,x
    sta $67f8,x
+
    dex
    bpl -
    dec map_mode
atlas_return:
    rts
atlas_row:
    ldx atlas_line
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    txa
    and #7
    sta map_b
    txa
    lsr
    lsr
    lsr
    lsr
    ora #$60
    sta map_b+1
    ror
    and #128
    ora map_b
    sta map_b
    ldy #0
atlas_byte:
    ldx #8
-
    lda (srcptr),y
    cmp #1
    beq +
    cmp #31
    beq +
    clc
+
    rol gen_bits
    iny
    dex
    bne -
    sty gen_tile
    ldy #0
    lda gen_bits
    sta (map_b),y
    lda map_b
    clc
    adc #8
    sta map_b
    ldy gen_tile
    bpl atlas_byte
    inc atlas_line
    rts
