; The first HUD character row shares the bottom two scanlines with
; cooldown bars. Leave scanline zero clear for the bitmap split.
paint_powers:
    jsr check_shield
    ldx #11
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
    jsr badge_value
    cmp #0
    beq clear_power
    lda badges,y
    sta HUD_BITMAP+57,y
    lda badges+1,y
    sta HUD_BITMAP+58,y
    lda badges+2,y
    sta HUD_BITMAP+59,y
    lda badges+3,y
    sta HUD_BITMAP+60,y
    lda badges+4,y
    sta HUD_BITMAP+61,y
    lda #$90
    cpx #0
    bne +
    lda #$30
+
    sta HUD_SCREEN+7,x
    rts
clear_power:
    sta HUD_BITMAP+57,y
    sta HUD_BITMAP+58,y
    sta HUD_BITMAP+59,y
    sta HUD_BITMAP+60,y
    sta HUD_BITMAP+61,y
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
    !byte 126,66,66,36,24
; The minimap outline ends in column 38. Fit FL and two 3x5 digits
; entirely in column 39, with one pixel between each pair.
floor_badge:
    lda #$10
    sta HUD_SCREEN+79
    sta HUD_SCREEN+119
    lda title+21
    sec
    sbc #48
    tax
    ldy digit_index,x
    lda title+22
    sec
    sbc #48
    tax
    lda digit_index,x
    tax
    lda #0
    sta badge_pos
-
    lda numbers,y
    asl
    asl
    sta g_tmp
    lda numbers,x
    lsr
    lsr
    ora g_tmp
    stx badge_digit
    ldx badge_pos
    sta HUD_BITMAP+640+312+2,x
    lda floor_letters,x
    sta HUD_BITMAP+320+312+2,x
    inc badge_pos
    ldx badge_digit
    inx
    iny
    lda badge_pos
    cmp #5
    bcc -

    rts
badge_pos: !byte 0
badge_digit: !byte 0
floor_letters: !byte $e8,$88,$c8,$88,$8e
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
