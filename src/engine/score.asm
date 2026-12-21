; Patch the two absolute indexed reads only between scores. A normal
; music tick costs the same regardless of the track or screen mode.
song: !byte 0
lead_lo: !byte <melody,<bells,<march
lead_hi: !byte >melody,>bells,>march
next_song:
    ldx song
    inx
    cpx #3
    bcc select_song
    ldx #0
select_song:
    stx song
    lda lead_lo,x
    sta lead_read+1
    clc
    adc #128
    sta bass_read+1
    lda lead_hi,x
    sta lead_read+2
    adc #0
    sta bass_read+2
    rts
