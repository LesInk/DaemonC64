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
!for i,0,len(fields)-1 {
    lda fields[i]
    sta SAVE_META+13+i
}
    rts
