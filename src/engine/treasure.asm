; Tier thresholds count outcomes out of 32. Each row covers two floors.
; A roll below the first threshold is common, then uncommon, epic,
; rare, legendary, mythic and finally unique. Deep enemies can drop all
; ten equipment types. Placement checks run after the body's removal.
rarity_ink: !byte 12,1,6,7,8,4,9
rarity_cut:
    !byte 23,30,32,32,32,32
    !byte 20,28,31,32,32,32
    !byte 16,25,30,32,32,32
    !byte 12,22,28,31,32,32
    !byte  9,18,25,30,32,32
    !byte  6,14,22,28,31,32
    !byte  4,11,19,26,30,31
    !byte  2, 8,16,24,28,30
tier_row: !byte 0,6,12,18,24,30,36,42
; Sample a 200-way table, rejecting the upper tail rather than using
; biased modulo arithmetic. Gold, potion, equipment and no drop are exclusive.
roll_loot:
    jsr random
    cmp #200
    bcs roll_loot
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
    ; of one draw. Keep five bits for tier. Spread the 54 gear rolls
    ; across ten classes with the remaining three bits as an offset.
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
    ldx #0
    cmp #64
    bcc +
    inx
    cmp #90
    bcc +
    inx
    cmp #99
    bcc +
    inx
+
    lda coin_tiles,x
    rts
coin_tiles: !byte 17,41,42,43
floor_loot:
    lda loot_cycle,x
    cmp #18
    beq roll_shield
    cmp #26
    bne plain_done_floor
    lda #1
    bne roll_quality
roll_shield:
    lda #6
roll_quality:
    ; Derive tier from the high bits of this site's loot roll. Avoid
    ; perturbing spawn directions or the layout sequence.
    pha
    lda seed
    eor seed+1
split_tier:
    ; The other three bits selected the floor pickup. Use the remaining
    ; five for rarity without advancing the procedural layout sequence.
    lsr
    lsr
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
gold_word: !scr " gold"
loot_data_end:
