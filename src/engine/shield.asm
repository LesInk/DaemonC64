; An equipped shield charges one physical block in 16 half-second
; pulses. No stacking. Removing it discards the charge. The counter
; advances on the existing power clock, so pauses cost no time.
shield_clock: !byte 0
check_shield:
    lda pack+6
    bne block_done
    sta shield_clock
block_done:
    rts
charge_block:
    lda pack+6
    beq block_done
    lda shield_clock
    cmp #16
    bcs block_done
    inc shield_clock
    cmp #15
    bne block_done
    beq show_block
use_block:
    ; Grace and Cross already prevent this hit. Keep the block.
    lda invincible
    bne block_done
    sta shield_clock
show_block:
    ldx #11
    jmp paint_power

; The icon and its hover target consult the same state. Power index
; zero is the current ward, 1..10 are passives, 11 is a ready shield.
badge_value:
    cpx #0
    bne +
    lda ward
    rts
+
    cpx #11
    bne +
    lda shield_clock
    and #16
    rts
+
    lda power,x
    rts
