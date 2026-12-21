; The first HUD character row shares the bottom two scanlines with
; cooldown bars. Icons occupy only its top five scanlines.
paint_powers:
    ldx #10
-
    jsr paint_power
    dex
    bpl -
    rts
paint_power:
    txa
    asl
    asl
    asl
    tay
    lda power,x
    cpx #0
    bne +
    lda ward
+
    cmp #0
    beq clear_power
    lda badges,y
    sta HUD_BITMAP+56,y
    lda badges+1,y
    sta HUD_BITMAP+57,y
    lda badges+2,y
    sta HUD_BITMAP+58,y
    lda badges+3,y
    sta HUD_BITMAP+59,y
    lda badges+4,y
    sta HUD_BITMAP+60,y
    lda #$90
    cpx #0
    bne +
    lda #$30
+
    sta HUD_SCREEN+7,x
    rts
clear_power:
    sta HUD_BITMAP+56,y
    sta HUD_BITMAP+57,y
    sta HUD_BITMAP+58,y
    sta HUD_BITMAP+59,y
    sta HUD_BITMAP+60,y
    rts
badges:
    !byte 124,84,124,56,16,0,0,0
    !byte 108,254,124,56,16,0,0,0
    !byte 8,4,254,4,8,0,0,0
    !byte 16,56,124,124,56,0,0,0
    !byte 16,16,124,16,16,0,0,0
    !byte 84,124,124,108,108,0,0,0
    !byte 16,20,92,124,56,0,0,0
    !byte 28,48,124,24,112,0,0,0
    !byte 124,40,16,40,124,0,0,0
    !byte 56,16,124,124,56,0,0,0
    !byte 72,36,18,36,72,0,0,0
; Right margin next to the 32-pixel map. Draw FL over the two digits.
floor_badge:
    ldx #7
-
    lda $4800+6*8,x
    sta HUD_BITMAP+320+304,x
    lda $4800+12*8,x
    sta HUD_BITMAP+320+312,x
    dex
    bpl -
    ldx #1
-
    lda #$10
    sta HUD_SCREEN+78,x
    sta HUD_SCREEN+118,x
    lda title+21,x
    sec
    sbc #48
    tay
    lda digit_index,y
    tay
    txa
    pha
    asl
    asl
    asl
    tax
!for i,0,4 {
    lda numbers+i,y
    sta HUD_BITMAP+640+304+2+i,x
}
    pla
    tax
    dex
    bpl -
    rts
; Three aligned VIC sprites. Enemy bullets, ordinary flames and the
; final boss's larger hollow fireball read differently at a glance.
!if * > $7340 { !error "Stats overlap projectile sprites" }
* = $7340
    !fill 8*3,0
    !byte 0,$1c,0, 0,$3e,0, 0,$36,0, 0,$3e,0, 0,$1c,0
    !fill 25,0
    !fill 5*3,0
    !byte 0,$08,0, 0,$18,0, 0,$1a,0, 0,$5e,0, 0,$7f,0
    !byte 0,$77,0, 0,$63,0, 0,$36,0, 0,$1c,0
    !fill 22,0
    !fill 3*3,0
    !byte 0,$04,0, 0,$0c,0, 0,$1c,0, 0,$9c,$80, 0,$fd,$80
    !byte 1,$ff,$c0, 1,$ef,$c0, 3,$c7,$e0, 3,$93,$e0
    !byte 1,$39,$c0, 1,$bb,$c0, 0,$c7,$80, 0,$7f,0, 0,$3e,0
    !fill 13,0
effects_end:
