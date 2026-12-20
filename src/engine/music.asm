; A two-voice original minor-key loop. Voice 1 carries the pulse melody,
; voice 2 the triangle bass. Reserve voice 3 for short priority envelopes.
music_clock: !byte 1
music_index: !byte 31
fx_tone: !byte 0
fx_pending: !byte 0
fx_time: !byte 0
fx_priority: !byte 0
sound_init:
    jsr sound_pause
    lda #$0b
    sta $d418
    lda #$24
    sta $d405
    sta $d40c
    lda #$68
    sta $d406
    sta $d40d
    lda #5
    sta $d403
    lda #$05
    sta $d413
    lda #$43
    sta $d414
    rts
sound_pause:
    lda #0
    sta $d404
    sta $d40b
    sta $d412
    sta fx_time
    sta fx_priority
    rts
audio_tick:
    dec music_clock
    beq music_next
    lda music_clock
    cmp #3
    bne audio_events
    lda #$40
    sta $d404
    jmp audio_events
music_next:
!if PAL { lda #11 } else { lda #13 }
    sta music_clock
    inc music_index
    lda music_index
    and #31
    sta music_index
    tax
    ldy melody,x
    lda note_lo,y
    sta $d400
    lda note_hi,y
    sta $d401
    lda #$41
    sta $d404
    txa
    and #3
    bne audio_events
    lda #$10
    sta $d40b
    txa
    lsr
    lsr
    tax
    ldy bass,x
    lda note_hi,y
    lsr
    sta $d408
    lda note_lo,y
    ror
    sta $d407
    lda #$11
    sta $d40b
audio_events:
    ldx fx_pending
    lda #0
    sta fx_pending
    cpx fx_priority
    bcc fx_decay
    cpx #0
    beq fx_decay
    stx fx_priority
    lda #0
    sta $d412
    lda fx_pitch,x
    sta fx_tone
    sta $d40f
    lda fx_len,x
    sta fx_time
    lda fx_wave,x
    sta $d412
    rts
fx_decay:
    lda fx_time
    beq +
    dec fx_time
    beq fx_end
    dec fx_tone
    lda fx_tone
    sta $d40f
+
    rts
fx_end:
    lda #0
    sta $d412
    sta fx_priority
    rts
fx_pitch: !byte 0,46,26,18
fx_wave: !byte 0,$21,$81,$81
fx_len: !byte 0,5,7,12
melody:
    !byte 3,6,8,10,9,6,8,6,2,5,7,9,8,5,7,5
    !byte 1,4,6,8,10,8,6,4,0,3,5,7,9,7,5,3
bass: !byte 3,3,2,2,1,1,0,0
!if PAL {
note_lo: !byte 133,179,220,181,6,209,103,184,107,13,163
note_hi: !byte 6,7,8,9,11,12,15,17,19,22,25
} else {
note_lo: !byte 72,105,137,90,158,90,210,18,180,60,180
note_hi: !byte 6,7,8,9,10,12,14,17,18,21,24
}
