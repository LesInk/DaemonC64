; The portable byte also identifies a deterministic item template. Rebuild
; totals only on equipment changes. Combat reads the cached derived values.
; Stat indices 0..4 STR INT DEX CON fire, 5..7 melee, ranged and defense.
stats_base = $066b
strength = stats_base
intellect = stats_base+1
dexterity = stats_base+2
constitution = stats_base+3
fire_res = stats_base+4
power = $0673                 ; ward, then one passive for each unique
pulse = $0680
ward = $0681
ward_phase = $0682
ward_max = $0683
regen_ticks = $0684
hp_recovery = $0685
spell_bonus = $0686
shot_bonus = $0687
heal_size = $0688
mana_size = $0689
    !if mana_size != heal_size+1 { !error "Indexed potion use needs adjacent drink sizes" }
mod_left = $068c
mod_next = $068d
slot_index = $068e
hp_scale = $0690
mp_scale = $06aa

base_id: !byte 5,6,1,3,7,7,4,0,2,3
base_amt: !byte 2,2,2,2,1,1,1,2,2,2
first_mod: !byte 0,2,1,3,3,0,1,2,0,2
mod_count: !byte 0,1,2,3,3,4,3
; Enumerate exactly the same modifiers for hover and equipment.
unpack:
    pha
    and #15
    sta item_type
    tax
    lda first_mod-1,x
    sta mod_next
    pla
    lsr
    lsr
    lsr
    lsr
    sta item_rank
    cmp #5
    bne +
    ldy #0
    sty mod_next
+
    tay
    lda mod_count,y
    sta mod_left
    lda base_amt-1,x
    clc
    adc item_step
    ldy base_id-1,x
    rts
next_mod:
    ldy mod_next
    inc mod_next
    lda mod_next
    cmp #5
    bcc +
    lda #0
    sta mod_next
+
    dec mod_left
    lda #4
    cpy #4
    bne +
    lda #1
+
    clc
    adc item_step
    rts

recalc:
    lda #0
    ldx #18
-
    sta stats_base,x
    dex
    bpl -
    ldx #3
-
    lda permanent,x
    sta stats_base,x
    dex
    bpl -
    ldx #10
gear_next:
    stx slot_index
    lda levels,x
    sta gear_level
    jsr level_step
    lda pack,x
    beq gear_done
    jsr unpack
apply_mod:
    clc
    adc stats_base,y
    sta stats_base,y
    lda mod_left
    beq check_power
    jsr next_mod
    jmp apply_mod
check_power:
    lda item_rank
    cmp #4
    bcc gear_done
    jsr apply_power
gear_done:
    ldx slot_index
    dex
    bpl gear_next
    lda stats_base+7
    sta armor_rating
    lda strength
    jsr eighth
    adc stats_base+5
    adc #2
    sta attack_rating
    sta stats_base+5
    lda dexterity
    jsr eighth
    adc stats_base+6
    adc power+2               ; Piercing bow
    sta shot_bonus
    sta stats_base+6
    lda intellect
    jsr eighth
    sta spell_bonus
    asl
    sta regen_ticks
    asl
    adc #100
    sta max_mp
    lsr
    sta mana_size
    ; An INT step saves about 40 ms on both video standards. NTSC
    ; alternates two and three ticks, PAL always saves two ticks.
!if PAL = 0 {
    lda spell_bonus
    lsr
    clc
    adc regen_ticks
    sta regen_ticks
}
    lda #HALF_SECOND
    sec
    sbc regen_ticks
    bcc +
    cmp #HALF_SECOND/6
    bcs ++
+
    lda #HALF_SECOND/6
++
    jsr haste_interval
    sta regen_ticks
    lda constitution
    jsr eighth
    sta hp_recovery
    adc fire_res
    sta fire_res
    lda hp_recovery
    asl
    adc #20
    sta max_hp
    ldx power+9               ; unique belt
    bne +
    lsr
+
    sta heal_size
    ldx #1
cap_resources:
    lda max_hp,x
    cmp health,x
    bcs +
    sta health,x
+
    dex
    bpl cap_resources
    lda power
    bne +
    sta ward
    sta ward_phase
    sta pulse
+
    rts
refresh_scales:
    ; Changing equipment may change a bulb's height at the same HP/MP.
    lda #$ff
    sta orb_stable
    sta orb_stable+1
    ; Recompute both liquid scales. Entry i holds floor(i*max/25).
    lda #0
    sta hp_scale
    sta mp_scale
    sta scale_hp
    sta scale_mp
    ldx #0
-
    lda scale_hp
    clc
    adc max_hp
    ldy hp_scale,x
    jsr scale_one
    sta scale_hp
    tya
    sta hp_scale+1,x
    lda scale_mp
    clc
    adc max_mp
    ldy mp_scale,x
    jsr scale_one
    sta scale_mp
    tya
    sta mp_scale+1,x
    inx
    cpx #25
    bcc -
    jsr cap_numbers
    jmp paint_powers
scale_one:
    cmp #25
    bcc +
    sbc #25
    iny
    bne scale_one
+
    rts
scale_hp: !byte 0
scale_mp: !byte 0
eighth:
    lsr
    lsr
    lsr
    clc
    rts

; One pulse per half second of active play. A five second ward returns
; every ten seconds, with capacity based on the equipped ward's tier.
powers_tick:
    lda pulse
    beq pulse_now
    dec pulse
    rts
pulse_now:
    lda #HALF_SECOND-1
    sta pulse
    jsr charge_block
    lda power
    beq recover_life
    ldx ward_phase
    bne tick_ward
    sta ward
    sta ward_max
    ldx #0
    jsr paint_power
tick_ward:
    inc ward_phase
    lda ward_phase
    cmp #11
    bne +
    lda #0
    sta ward
    tax
    jsr paint_power
+
    lda ward_phase
    cmp #20
    bcc +
    lda #0
    sta ward_phase
+
recover_life:
    inc recovery_phase
    lda recovery_phase
    and #7
    bne power_done
    lda hp_recovery
    beq power_done
    clc
    adc health
    cmp max_hp
    bcc +
    lda max_hp
+
    sta health
power_done:
    rts
gear_end:
