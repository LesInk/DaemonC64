; Tier thresholds count outcomes out of 128. Each row covers two floors.
; A roll below the first threshold is common, then uncommon, epic,
; rare, legendary, mythic and finally unique. Deep enemies can drop all
; ten equipment types. Placement checks run after the body's removal.
rarity_ink: !byte 12,1,6,7,8,4,9
rarity_cut:
    !byte 92,120,128,128,128,128
    !byte 80,112,124,128,128,128
    !byte 64,100,120,128,128,128
    !byte 48, 88,112,124,128,128
    !byte 36, 72,100,120,128,128
    !byte 30, 62, 96,122,126,128
    !byte 18, 48, 89,121,125,127
    !byte 10, 36, 77,116,124,127
tier_row: !byte 0,6,12,18,24,30,36,42
; Sample a 200-way table, rejecting the upper tail rather than using
; biased modulo arithmetic. Gold, potion, equipment and no drop are exclusive.
roll_loot:
    ldx a_actor
    jsr elite_test
    bne normal_roll
    jmp elite_drop
normal_roll:
    jsr random
    cmp #200
    bcs normal_roll
    cmp #100
    bcc roll_gold
    ldx a_actor
    ldy a_size,x
    ldx potion_base-1,y
    stx g_tmp
    ldx potions
    txa
    clc
    adc g_tmp
    tax
    ; Recover the accepted roll from the LFSR without advancing it.
    lda seed
    eor seed+1
    cmp potion_limit,x
    bcc roll_bottle
    cmp #146
    bcc no_loot
    ; Consecutive LFSR outputs share bits. Using one for class and
    ; the next for rarity would stop half the classes rolling unique.
    ; The accepted XOR and the high state byte are independent parts
    ; of one draw. Spread the 54 gear rolls across ten classes
    ; with a rotating offset. Every class can roll every unlocked tier.
    sbc #146
    sta g_tmp
    lda seed+1
    and #7
    asl
    asl
    adc g_tmp
-
    cmp #10
    bcc +
    sbc #10
    bcs -
+
    adc #1
    pha
    lda seed+1
    jmp split_tier
no_loot:
    lda #0
    rts
roll_bottle:
    lda #22
    rts
potion_base: !byte 0,5,10
; Remaining HP bottles 0..4, global cap 20/200.
potion_limit: !byte 104,103,103,102,102,120,117,115,112,110,120,120,120,120,120
roll_gold:
    ; A 0..99 roll plus two per floor and five per size step.
    ldx a_actor
    ldy a_size,x
    clc
    adc size_gold-1,y
    adc depth
    adc depth
    ldx #0
    cmp #91
    bcc +
    inx
    cmp #113
    bcc +
    inx
    cmp #139
    bcc +
    inx
+
    lda coin_tiles,x
    rts
size_gold: !byte 0,5,10
coin_tiles: !byte 17,41,42,43
floor_loot:
    lda loot_cycle,x
    cmp #18
    bne plain_done_floor
    ; Low XOR bits select the pickup, so take the class from the
    ; high nibble. Keep the map's random sequence unchanged.
    lda seed
    lsr
    lsr
    lsr
    lsr
    tax
    lda floor_kind,x
    pha
    lda seed+1
split_tier:
    lsr
    sta tier_sample
    lda depth
    sec
    sbc #1
    lsr
    tax
    ldy tier_row,x
    ldx #$80
tier_compare:
    lda tier_sample
    cmp rarity_cut,y
    bcc tier_done
    iny
    txa
    clc
    adc #16
    tax
    cpx #$e0
    bcc tier_compare
tier_done:
    stx tier_bits
    lda depth
    asl
    cmp char_level
    bcc +
    lda char_level
+
    sec
    sbc #1
    sta gear_level
    pla
    ora tier_bits
    rts
floor_kind: !byte 1,2,3,4,5,6,7,8,9,10,1,2,4,5,6,7
tier_sample: !byte 0
tier_bits: !byte 0
plain_done_floor:
    rts

; Each picture has a concrete stack value. Credit the entire pile and
; stamp the same value on the short-lived pickup notice.
coin_count:
    cmp #17
    beq single_coin
    sec
    sbc #40
    tax
    lda coin_low,x
    jsr credit
    cpx #3
    bne coin_message
    ldx #3
-
    lda #250
    jsr credit
    dex
    bne -
    ldx #3
    bne coin_message
single_coin:
    jsr add_coin
    ldx #0
coin_message:
    stx coin_size
    lda #23
    jsr hud_notice
    ldx coin_size
    beq +
    txa
    tay
-
    lda #48
    sta $4401,x
    dex
    bne -
    ldx #0
-
    lda gold_word,x
    sta $4402,y
    iny
    inx
    cpx #5
    bne -
+
    rts
coin_size: !byte 0
coin_low: !byte 1,10,100,250
gold_word = quote_text+8
loot_data_end:
