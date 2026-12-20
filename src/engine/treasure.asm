; Inventory bytes are TTTT:KKKK (tier 0..6, kind 1..10).
; On the ground, $a0..$ff each encode one of six colored sets of
; shield/sword quadrants and eight single-cell satchels. Common equipment
; keeps the original IDs, so old maps and the town counter still work.
rarity_ink: !byte 12,1,6,7,8,4,9
plain_tile: !byte 18,19,20,21,26,23,24,40,32,33,34,35,36,37,38,39
kind_offset: !byte 0,4,8,9,10,11,0,12,13,14,15
rank_roll: !byte 0,0,0,0,0,0,16,16,16,16,32,32,48,64,80,96
; Return the canonical tile in A, tier bits in loot_rank.
plain:
    ldx #0
    stx loot_rank
    cmp #160
    bcc plain_done
    pha
    and #$f0
    sec
    sbc #$90
    sta loot_rank
    pla
    and #15
    tax
    lda plain_tile,x
plain_done:
    rts
; Convert a portable gear byte back to the appropriate top-left tile.
gear_tile:
    pha
    and #15
    tax
    pla
    and #$f0
    beq common_tile
    clc
    adc #$90
    ora kind_offset,x
    rts
common_tile:
    lda loot_code,x
    rts
loot_rank: !byte 0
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
    ; The accepted roll is low XOR high. Its low seed byte is
    ; independent of that roll. Split the byte into disjoint fields
    ; so every equipment kind can occur at every rarity.
    lda seed
    and #7
    tax
    lda loot_kind,x
    pha
    lda seed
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
    lsr
    lsr
    lsr
    and #15
    tax
    pla
    ora rank_roll,x
    jmp gear_tile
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
