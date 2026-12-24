; The actor table is interleaved by size. Choosing a residue modulo 32
; yields eight evenly scheduled elites with no extra per-monster RAM.
; Alternate between small, medium and large squads. $ff disables them.
elite_slot: !byte 255
elite_schedule:
    !byte 255,255,255,24,26,25,24,26,25,24,26,25,24,26,25,255
elite_test:
    txa
    and #31
    cmp elite_slot
    rts
elite_health:
    pha
    jsr elite_test
    bne +
    pla
    asl
    rts
+
    pla
    rts
elite_xp:
    jsr elite_test
    bne normal_xp
    lda xp_by_size-1,y
    asl
    clc
    adc xp_by_size-1,y
    rts
normal_xp:
    lda xp_by_size-1,y
    rts

; An elite always rolls equipment. Raise a poor roll to uncommon
; or, from floor 9, epic. A 2x2 placement must still be legal.
elite_roll:
    jsr random
    and #15
    tax
    lda floor_kind,x
    pha
    lda seed+1
    jmp split_tier
elite_drop:
    ; split_tier pops the packed type before returning to this call.
    jsr elite_roll
    ldx depth
    cpx #9
    bcs +
    cmp #$90
    bcs elite_gear
    ora #$10
    rts
+
    cmp #$a0
    bcs elite_gear
    and #15
    ora #$a0
    rts
elite_gear:
    ; drop_coin branches on N/Z. CMP above describes the difference
    ; from the minimum, so restore the flags for the actual item byte.
    ora #0
elite_result:
    rts

; Armor takes one quarter off physical hits (round down the reduction).
; Frenzy shortens recovery on regular turns, never a stun or double hit.
elite_armor:
    lda outgoing_type
    bne elite_result
    jsr elite_test
    bne elite_result
    lda damage
    lsr
    lsr
    sta g_tmp
    lda damage
    sec
    sbc g_tmp
    sta damage
    rts
elite_haste:
    lda turn_trait
    bmi elite_result
    lda enemy_phase,x
    bmi elite_result
    beq elite_result
    dec enemy_phase,x
    rts

; One trait per elite. Bits 5 and 6 repeat in the second half of
; the actor table. Check the low five bits first, including in the
; arena where no ID is elite. Keep X intact for movement and attacks.
BURNING_ELITE = 0
VAMPIRIC_ELITE = 32
EXPLOSIVE_ELITE = 64
ENCHANTED_ELITE = 96
elite_trait:
    jsr elite_test
    beq +
    lda #255
    rts
+
    txa
    and #96
    rts
elite_index:
    txa
    lsr
    lsr
    lsr
    lsr
    lsr
    and #3
    tay
    rts
elite_colors: !byte 8,10,7,3

; Color one ID per frame. The world and scrolling tables keep ordinary
; species tile IDs. Skip clipped footprints and active damage flashes.
elite_glow:
    lda elite_slot
    bmi glow_off
    lda a_play
    asl
    asl
    asl
    asl
    asl
    ora elite_slot
    tax
    lda enemy_hp,x
    beq glow_off
    lda enemy_flash,x
    beq +
glow_off:
    rts
+
    jsr elite_index
    lda a_play
    and #24
    bne +
    lda #1
    bne ++
+
    lda elite_colors,y
++
    sta elite_ink
    lda a_y,x
    sec
    sbc coarse_y
    cmp tip_rows
    bcc glow_off
    tay
    clc
    adc a_size,x
    bcs glow_off
    cmp #19
    bcs glow_off
    lda screen_lo,y
    sta dstptr
    lda screen_hi,y
    clc
    adc #$94
    sta dstptr+1
    lda a_x,x
    sec
    sbc coarse_x
    beq glow_done
    tay
    clc
    adc a_size,x
    bcs glow_done
    cmp #34
    bcs glow_done
    dey
    lda a_size,x
    tax
    stx glow_row
glow_next:
    lda elite_ink
    sta (dstptr),y
    cpx #2
    bcc glow_done
    iny
    sta (dstptr),y
    cpx #3
    bcc +
    iny
    sta (dstptr),y
    dey
+
    dey
    tya
    clc
    adc #40
    tay
    dec glow_row
    bne glow_next
glow_done:
    rts
glow_row: !byte 0
elite_ink: !byte 0
