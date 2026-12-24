; Ordinary HP and damage after armor use the same curve. Normal
; preserves the input. Casual subtracts a quarter, Nightmare adds half on hits
; and one quarter on HP. Keep X (actor ID).
challenge_hp:
    jsr elite_health
    ldy difficulty
    cpy #1
    beq challenge_end
    sta g_tmp
    lsr
    lsr
    cpy #2
    bcc scale_down
scale_up:
    clc
    adc g_tmp
challenge_end:
    rts
challenge_harm:
    ldy difficulty
    cpy #1
    beq challenge_end
    sta g_tmp
    lsr
    cpy #2
    bcs scale_up
    lsr
scale_down:
    sta scale_part
    lda g_tmp
    sec
    sbc scale_part
    rts
scale_part: !byte 0

choose_tax:
    ldx #10
    lda difficulty
    cmp #2
    bne +
    ldx #4
+
    stx death_divisor
    jmp clear_harm
death_divisor: !byte 10
; The hit amount appears over the left edge of the playfield
; for the duration of the red flash. The camera owns the center.
queue_harm:
    lda g_tmp
    sta last_harm
    rts
last_harm: !byte 0
flash_harm:
    dec player_flash
    beq clear_harm
    cpx #12
    bne challenge_end
    lda last_harm
    jsr two_digits
    stx $4429
    ldx #12
    sta $442a
    lda #45
    sta $4428
    lda #10
    bne harm_ink
clear_harm:
    lda #0
harm_ink:
    sta $d828
    sta $d829
    sta $d82a
    rts
