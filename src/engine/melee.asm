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
    ; Expiry runs between targeting and casting. If a dying monster
    ; vanished in this very tick the saved cursor label is stale.
    ; Never look up its replacement floor or loot in the actor list.
    lda (srcptr),y
    cmp ground_hover
    bne strike_done
    inc melee_flag
    jsr find_impact
    dec melee_flag
strike_done:
    rts
no_strike:
    lda mouse_right
    bne strike_done
    jmp hud_empty
melee_hit_target:
    lda enemy_hp,x
    beq strike_done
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
    ldy #0
    jsr restore_stat
+
    lda attack_rating
    sta damage
    jmp take_hit
