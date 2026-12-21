; A dry cast on an adjacent monster becomes a free slow strike.
; Resolve ownership from the targeted tile, then check the entire
; monster rectangle, including its far edge on larger creatures.
melee_flag: !byte 0
damage: !byte 0
impact_y: !byte 0
try_melee:
    lda mouse_target
    cmp #12
    bcc no_strike
    cmp #15
    bcs no_strike
    lda aim_x
    lsr
    lsr
    lsr
    clc
    adc coarse_x
    sta impact_x
    tay
    lda aim_y
    lsr
    lsr
    lsr
    clc
    adc coarse_y
    sta impact_y
    tax
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    lda (srcptr),y
    cmp #44
    bcs +
    cmp #17
    bcc +
    cmp #25
    bne no_strike
+
    inc melee_flag
    jsr find_impact
    dec melee_flag
strike_done:
    rts
no_strike:
    jmp hud_empty
melee_hit_target:
    lda a_x,x
    sec
    sbc a_x
    jsr ai_gap
    cmp #2
    bcs no_strike
    lda a_y,x
    sec
    sbc a_y
    jsr ai_gap
    cmp #2
    bcs no_strike
    lda swing_delay
    bne strike_done
    lda #30
    sta swing_delay
    lda #PHYSICAL
    sta outgoing_type
    lda power+1
    beq +
    lda health
    cmp max_hp
    bcs +
    inc health
+
    lda attack_rating
    sta damage
    jmp take_hit
