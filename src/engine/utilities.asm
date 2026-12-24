; R and F are rising edges on the existing PA2 scan. They share the
; cooldown and HUD indicator of Nova and Cross. No extra ability can
; bypass a running timer by changing the selected mouse weapon.
cast_support:
    lda utility_edge
    beq support_done
    and #2
    beq cast_guard
    ldx #5
    lda health
    cmp max_hp
    bcs support_fail
    lda #24
    ldy pack+4              ; an epic or better amulet saves 6 mana
    cpy #$20
    bcc +
    lda #18
+
    sta support_cost
    jsr support_spend
    bcc support_fail
    lda max_hp
    lsr
    lsr
    ldy #0
    jmp restore_stat
cast_guard:
    ldx #3
    lda invincible
    bne support_fail
    lda #18
    sta support_cost
    jsr support_spend
    bcc support_fail
    lda #2*HALF_SECOND
    ldy pack+6              ; an epic or better shield adds half a second
    cpy #$20
    bcc +
    lda #3*HALF_SECOND
+
    sta invincible
support_done:
    rts
support_fail:
    lda #4
    jmp request_sound
support_spend:
    lda skill_delay,x
    beq +
    clc
    rts
+
    lda mana
    sec
    sbc support_cost
    bcc support_done
    sta mana
    lda skill_max,x
    sta skill_delay,x
    stx hud_cursor
    lda #1
    jsr request_sound
    sec
    rts
support_cost: !byte 0
