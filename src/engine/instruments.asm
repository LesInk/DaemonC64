; X selects the lead and bass settings in music.asm. Both voices are
; silent on entry, either from reset_song or the gap between tracks.
; Patch the immediate operands in RAM just like the score pointers.
; Gate off and on must use the same waveform, including during release.
; The normal tick, the effects voice and the master volume are untouched.
set_instruments:
    lda #$05                  ; undo the wider battle pulse on any exit
    sta $d403
    lda lead_wave,x
    sta lead_gate_off+1
    ora #1
    sta lead_gate_on+1
    lda bass_wave,x
    sta bass_gate_off+1
    ora #1
    sta bass_gate_on+1
    lda lead_ad,x
    sta $d405
    lda lead_sr,x
    sta $d406
    lda bass_width,x
    sta $d40a
    lda bass_ad,x
    sta $d40c
    lda bass_sr,x
    sta $d40d
    rts
