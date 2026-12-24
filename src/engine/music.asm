; SID voice 1 carries the melody. Voice 2 plays bass on floors 1..15
; and drums on floor 16. The title, town and victory use voice 1 alone.
; Voice 3 stays available for effects.
; Each score chooses both instruments once at entry, before the first tick.
music_loops: !byte 4
music_clock: !byte 1
music_index: !byte 255
music_rest: !byte 0             ; number of half seconds remaining
music_volume: !byte 1
fx_tone: !byte 0
fx_pending: !byte 0
fx_time: !byte 0
fx_priority: !byte 0
sound_init:
    jsr sound_pause
    lda music_volume
    jsr set_volume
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
; Run once per video frame during play, including both pan stages.
; The score rests independently of the effect channel and modal UI.
audio_tick:
    lda music_on
    bne +
    jmp audio_events
+
    lda song
    cmp #TOWN_SONG
    bcc +
    jmp solo_tick
+
    dec music_clock
    beq music_next
music_release:
    lda music_clock
    cmp #3
    beq +
    jmp audio_events
+
lead_gate_off:
    lda #$40
    sta $d404
    jmp audio_events
music_next:
    lda music_rest
    beq music_advance
    dec music_rest
    bne music_wait
    jsr next_song
    lda #4
    sta music_loops
    lda #255
    sta music_index
music_advance:
    inc music_index
    ldx music_index
    bpl music_note
    dec music_loops
    beq +
    ldx #0
    stx music_index
    beq music_note
+
    ; After all 128 steps, disconnect both waveforms for ten seconds.
    ; Keep the global volume available to the effects channel.
    lda #0
    sta $d404
    sta $d40b
    lda #0
    sta music_volume
    ldx fx_priority
    bne +
    jsr set_volume
+
    lda #20
    sta music_rest
music_wait:
    lda #HALF_SECOND
    sta music_clock
    jmp audio_events
music_note:
!if PAL { lda #11 } else { lda #13 }
    sta music_clock
    lda #11
    ldy music_loops
    cpy #4
    bne +
    cpx #10
    bcs store_note
    ; First ten notes climb from 1 to 10. The last ten descend from
    ; 10 to 1. All interior notes use 11, so no 128-byte table is needed.
    txa
    clc
    adc #1
    bne store_note
+
    cpy #1
    bne store_note
    cpx #118
    bcc store_note
    txa
    eor #127
    clc
    adc #1
store_note:
    sta music_volume
    ldy fx_priority
    bne +
    jsr set_volume
+
lead_read:
    ldy melody,x
    bmi music_bass
    lda note_lo,y
    sta $d400
    lda note_hi,y
    sta $d401
lead_gate_on:
    lda #$41
    sta $d404
music_bass:
    txa
    and #3
    bne audio_events
bass_gate_off:
    lda #$10
    sta $d40b
    txa
    lsr
    lsr
    tax
bass_read:
    ldy bass,x
    lda note_hi,y
    lsr
    sta $d408
    lda note_lo,y
    ror
    sta $d407
bass_gate_on:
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
    cpx #5
    bne +
    lda #1
    sta fx_priority
+
    ; SID has only one master volume. Keep hits audible through a fade.
    lda #11
    jsr set_volume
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
    lda music_volume
    ldx music_on
    bne set_volume
    lda #0
    beq set_volume
set_volume:
    cmp master
    bcc +
    lda master
+
    sta $d418
    rts
deny:
    lda #4
    sta fx_pending
    rts
fx_pitch: !byte 0,46,26,18,22,62
fx_wave: !byte 0,$21,$81,$81,$21,$81
fx_len: !byte 0,5,7,12,19,28
; 128 steps in four phrases. A negative note leaves a space for bass.
; Start with the original motif, answer higher, break into shorter calls,
; then return to the opening figure and settle on the low tonic.
; Only Original's lead uses the second half of the pitch tables.
; Translate at assembly time to keep rests and the bass indices intact.
!macro original_lead .notes {
    !for .i,0,len(.notes)-1 {
        !if .notes[.i] < 0 {
            !byte $ff
        } else {
            !byte .notes[.i]+11
        }
    }
}
melody:
    +original_lead [3,6,8,10,9,6,8,6,2,5,7,9,8,5,7,5]
    +original_lead [1,4,6,8,10,8,6,4,0,3,5,7,9,7,5,3]
    +original_lead [6,8,10,8,9,8,6,-1,5,7,9,10,9,7,5,7]
    +original_lead [4,6,8,9,10,9,8,6,5,-1,7,8,9,7,5,-1]
    +original_lead [1,4,6,-1,8,6,4,-1,2,5,7,9,-1,7,5,2]
    +original_lead [3,6,8,-1,10,8,6,3,0,3,5,-1,7,5,3,-1]
    +original_lead [3,6,8,10,9,8,6,8,2,5,7,9,8,7,5,-1]
    +original_lead [1,4,6,8,6,4,5,3,0,3,5,7,6,5,3,-1]
bass:
    !byte 3,3,2,2,1,1,0,0,3,6,2,5,1,4,0,2
    !byte 1,4,2,5,3,6,0,3,3,3,2,2,1,0,0,3
!if *-melody != 160 { !error "Expected 128 notes and 32 bass steps" }
; The Bell Tower. Alternating high replies over a descending bass.
bells:
    !byte 10,6,3,6,8,6,3,6,9,5,2,5,7,5,2,5
    !byte 8,4,1,4,6,4,1,4,7,3,0,3,5,3,0,3
    !byte 8,6,3,6,10,6,3,6,7,5,2,5,9,5,2,5
    !byte 6,4,1,4,8,4,1,4,5,3,0,3,7,5,3,5
    !byte 10,8,6,3,10,8,6,3,9,7,5,2,9,7,5,2
    !byte 8,6,4,1,8,6,4,1,7,5,3,0,7,5,3,0
    !byte 6,3,6,8,10,8,6,3,5,2,5,7,9,7,5,2
    !byte 4,1,4,6,8,6,4,1,3,0,3,5,7,5,3,-1
    !byte 6,3,5,2,4,1,3,0,6,3,5,2,4,1,3,0
    !byte 3,6,2,5,1,4,0,3,3,6,2,5,1,4,0,0
; Ember March. A low ostinato and a rising answer in the second half.
march:
    !byte 0,3,0,3,5,3,0,3,0,3,0,3,6,5,3,0
    !byte 1,4,1,4,6,4,1,4,2,5,2,5,7,5,4,2
    !byte 0,3,0,3,5,3,0,3,0,3,0,3,8,6,5,3
    !byte 2,5,2,5,7,5,2,5,1,4,1,4,6,4,3,1
    !byte 3,6,3,8,3,9,3,10,5,7,5,9,5,8,5,7
    !byte 4,6,4,8,4,9,4,10,6,8,6,10,6,9,6,8
    !byte 5,7,5,9,5,8,5,7,4,6,4,8,4,7,4,6
    !byte 3,5,3,7,3,6,3,5,2,5,2,4,0,3,0,-1
    !byte 0,0,0,3,1,1,2,2,0,0,0,3,2,2,1,1
    !byte 3,3,5,5,4,4,6,6,5,5,4,4,3,3,2,0
!if march-bells != 160 | *-march != 160 { !error "Score length" }
; Keep the dungeon and bass tuning in slots 0..10. Divide the same
; SID words by four for Original, rounding half steps to the even
; register value used in the approved VICE recording.
!if PAL {
    !set dungeon_pitch = [$0685,$07b3,$08dc,$09b5,$0b06,$0cd1,$0f67,$11b8,$136b,$160d,$19a3]
} else {
    !set dungeon_pitch = [$0648,$0769,$0889,$095a,$0a9e,$0c5a,$0ed2,$1112,$12b4,$153c,$18b4]
}
!for i,0,10 {
    !set pitch = dungeon_pitch[i]
    !set dungeon_pitch = dungeon_pitch + [(pitch+1+((pitch>>2)&1))>>2]
}
note_lo: !for i,0,21 { !byte <dungeon_pitch[i] }
note_hi: !for i,0,21 { !byte >dungeon_pitch[i] }

; SID instrument parameters by score. The title and shop use column 0.
; The original pulse/triangle pair keeps its previous envelope values.
; Bell Tower pairs a struck triangle with a quiet narrow pulse. Ember
; March uses a slower sawtooth attack over short square-wave bass notes.
;                Original  Bell Tower  Ember March
lead_wave:  !byte $40,     $10,        $20
lead_ad:    !byte $24,     $05,        $54
lead_sr:    !byte $68,     $39,        $75
bass_wave:  !byte $10,     $40,        $40
bass_width: !byte $00,     $03,        $08
bass_ad:    !byte $24,     $65,        $15
bass_sr:    !byte $68,     $25,        $34
