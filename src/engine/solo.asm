; The three special cues share a lead instrument and pitch table. Song
; numbers 0..2 belong to the dungeon shuffle. None of these cues draw
; a new track or change the order of the remaining dungeon music.
TOWN_SONG = 3
BATTLE_SONG = 4
WIN_SONG = 5

; Keep a held lead note sounding across any intervening drum hits.
solo_tick:
    dec music_clock
    bne solo_done
    inc music_index
    cmp #BATTLE_SONG
    beq battle_step
    ldx #HALF_SECOND
    stx music_clock            ; preserve carry from the song comparison
    bcs win_step
    lda music_index
    and #31
    tax
    ldy town_steps,x
solo_note:
    bmi solo_done             ; $ff extends the previous note
    lda #$40
    sta $d404
    lda solo_lo,y
    sta $d400
    lda solo_hi,y
    sta $d401
    lda #$41
special_lead_strike:
    sta $d404
solo_done:
    jmp drum_tail

; The shuffle and rest counters are idle in the arena. Use them for
; the remaining lead duration and the next packed note respectively.
; The high nibble counts extra steps to hold. The low nibble selects
; slots 1..16 of the shared pitch table. Slot 0 is only used in town.
battle_step:
    jsr battle_tick
    bpl solo_done
    ldx music_rest
    inc music_rest
    lda battle_lead,x
    pha
    lsr
    lsr
    lsr
    lsr
    sta music_loops
    pla
    and #15
    tay
    iny                       ; one-based battle pitch
    bpl solo_note

; Saturate at the final hold so the 8-bit index cannot wrap and
; restart the fanfare while the player reads the victory panel.
win_step:
    ldx music_index
    cpx #32
    bcs win_release
    ldy win_steps,x
    bcc solo_note             ; CPX left carry clear, LDY set the hold flag
win_release:
    dec music_index
    jmp lead_gate_off
