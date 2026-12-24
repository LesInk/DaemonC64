; One sixteenth-note tick per call. The 8-bit step number wraps at
; the loop boundary, including the first step after returning from town.
battle_tick:
    lda music_index
    bne +
    sta music_loops
    sta music_rest
    ; A hollow lead with lower sustain makes space for the drum kit.
    ; The next track selection restores the usual pulse and envelopes.
    lda #$08
    sta $d403
    sta $d40a
    lda #$36
    sta $d406
    lda #0
+
    and #15
    tax
    lda battle_frames,x
    sta music_clock

    ; Two bits per hit, packed four to a byte. Shift the current hit
    ; into the low pair. Zero leaves the previous drum to decay.
    txa
    and #3
    tay
    lda music_index
    lsr
    lsr
    tax
    lda battle_hits,x
    jmp +
-
    lsr
    lsr
+
    dey
    bpl -
    and #3
    beq drum_done
    tax

    ; Voice 2 used to hold bass. Clear both the gate and sustain,
    ; and discard any fractional pitch left by the last dungeon song.
    ; The sound-effects routine retains exclusive control of voice 3.
    lda #0
    sta $d40b
    sta $d40d
    sta $d407
    lda drum_pitch-1,x
    sta $d408
    lda drum_ad-1,x
    sta $d40c
    lda drum_wave-1,x
drum_strike:
    sta $d40b
drum_done:
    dec music_loops            ; N set when the lead needs another note
    rts
