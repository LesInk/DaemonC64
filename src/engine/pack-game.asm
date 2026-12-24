; Called with I/O hidden. Keep the file layout independent of all
; linked addresses, emulation models and timer state.
pack_game:
    ldx #0
-
    lda drop_cursor,x
    sta SAVE_META+112,x
    inx
    cpx #141
    bne -
    ldx #10
-
    lda history+1024,x
    sta SAVE_META,x
    lda stock,x
    sta SAVE_META+96,x
    dex
    bpl -
    lda #$c5
    sta SAVE_META+11
    lda #1
    sta SAVE_META+12
    ldx #26
-
    lda pack,x
    sta SAVE_META+40,x
    lda levels,x
    sta SAVE_META+67,x
    dex
    bpl -
    ; Share the field address tables between the two transfer directions.
    ldy #0
    ldx #len(fields)-1
-
    jsr field_address
    lda (srcptr),y
    sta SAVE_META+13,x
    dex
    bpl -
    rts

; Called only after the complete record has passed validation. History
; and the item log live under I/O, like this routine.
unpack_game:
    ldx #0
-
    lda SAVE_META+112,x
    sta drop_cursor,x
    inx
    cpx #141
    bne -
    ldx #0
-
!for p,0,3 {
    lda SAVE_BASE+256*p,x
    sta history+256*p,x
}
    inx
    bne -
    ldx #10
-
    lda SAVE_META,x
    sta history+1024,x
    lda SAVE_META+96,x
    sta stock,x
    dex
    bpl -
    ldx #26
-
    lda SAVE_META+40,x
    sta pack,x
    lda SAVE_META+67,x
    sta levels,x
    dex
    bpl -
    ldy #0
    ldx #len(fields)-1
-
    jsr field_address
    lda SAVE_META+13,x
    sta (srcptr),y
    dex
    bpl -
    rts
field_address:
    lda field_lo,x
    sta srcptr
    lda field_hi,x
    sta srcptr+1
    rts
field_lo: !for i,0,len(fields)-1 { !byte <fields[i] }
field_hi: !for i,0,len(fields)-1 { !byte >fields[i] }
