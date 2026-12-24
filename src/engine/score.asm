; Patch the two absolute indexed reads only between scores. A normal
; music tick costs the same regardless of the track or screen mode.
song: !byte 0
lead_lo: !byte <melody,<bells,<march
lead_hi: !byte >melody,>bells,>march
; Draw a permutation of all three tracks. Select a fresh direction
; after the first track in each group, and forbid duplicates across
; group boundaries. Keep this state through trips to the counter.
last_track: !byte 255
shuffle_left: !byte 0
shuffle_step: !byte 1
next_song:
    lda last_track
    bpl choose_step
-
    lda $dd04
    and #3
    cmp #3
    bcs -
    tax
    bcc first_pick
choose_step:
    ldx shuffle_left
    cpx #1
    beq follow_step
    lda $dd04
    eor step_count
    and #1
    tax
    inx
    stx shuffle_step
follow_step:
    lda last_track
    clc
    adc shuffle_step
    cmp #3
    bcc +
    sbc #3
+
    tax
    lda shuffle_left
    beq first_pick
    dec shuffle_left
    jmp select_song
first_pick:
    lda #2
    sta shuffle_left
select_song:
    stx last_track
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
    jmp set_instruments       ; X still identifies the chosen dungeon score
