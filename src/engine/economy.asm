; Gear has a zero-based level byte alongside each packed tier/type.
; Panel selection leaves both bytes at the origin until a legal swap.
levels: !fill 27,0
bag_levels = levels+11
gear_level: !byte 0
tip_level: !byte 0
tip_side: !byte 0
item_step: !byte 0
dropped_gear: !byte 0

; Scale durability by footprint. Only the player sentinel and Cindermaw
; bypass this curve. The boss has its own health and attack profile.
spawn_health:
    lda spawn_hp,y
    cpx #0
    beq spawn_ready
-
    clc
    adc depth
    sec
    sbc #1
    dey
    bne -
    ldy a_size,x
    jsr challenge_hp
    ldy a_size,x
    rts
spawn_ready:
    rts

; Reclaim the dead actor's actual underlay first. For small actors
; try each of the four 2x2 squares containing the death cell. No
; candidate may cover a wall, another actor, a door or prior loot.
settle_gear:
    lda dropped_gear
    beq settle_done
    lda a_oldx
    sta gx
    lda a_oldy
    sta gy
    jsr box_free
    beq settle_here
    dec gx
    jsr box_free
    beq settle_here
    dec gy
    jsr box_free
    beq settle_here
    inc gx
    jsr box_free
    bne settle_done
settle_here:
    lda dropped_gear
    jsr place_item
    jsr remember_drop
    jmp box_dirty
settle_done:
    rts
shop_level:
    lda char_level
    sec
    sbc #1
    sta gear_level
    rts
shop_item:
    lda stock,x
    rts

; Roll once per floor. Visiting the fitting screen must neither
; reroll a quote nor consume random numbers from a suspended floor.
stock: !fill 11,0
stock_index: !byte 0
roll_stock:
    lda seed
    pha
    lda seed+1
    pha
    lda $dc04
    eor step_count
    sta seed
    lda $dd04
    ora #1
    sta seed+1
    ldx #10
-
    stx stock_index
    jsr stock_roll
    and #$7f
    cmp #$50
    bcc +
    and #15
    ora #$40
+
    ldx stock_index
    sta stock,x
    dex
    bpl -
    lda depth
    cmp #1
    bne +
    sta stock             ; a starter sword within the initial budget
+
    pla
    sta seed+1
    pla
    sta seed
    rts
stock_roll:
    lda slot_type,x
    pha
    jsr random
    jmp split_tier

; A single quote calculation for preview, sale and purchase. A sale
; fits in one byte even for level 32 unique armor (4+62+180).
type_value: !byte 2,3,1,3,4,2,3,2,1,2
rank_value: !byte 0,5,14,30,60,110,180
markup: !byte 5,6,7,8,9,10,10
sale_price:
    pha
    and #15
    tax
    lda gear_level
    asl
    adc type_value-1,x
    sta price_unit
    pla
    lsr
    lsr
    lsr
    lsr
    tax
    lda rank_value,x
    clc
    adc price_unit
    ldy #0
    rts
price_unit: !byte 0
buy_price:
    jsr sale_price
    sta price_unit
    lda markup,x
    tax
    lda #0
-
    clc
    adc price_unit
    bcc +
    iny
+
    dex
    bne -
    rts

; A/Y = low/high. XP and gold share the same right-aligned formatter.
digits4: !fill 4,0
decimal_lo: !byte <1000,100,10
decimal_hi: !byte >1000,0,0
decimal_work: !word 0
decimal4:
    sta decimal_work
    sty decimal_work+1
    ldx #0
decimal_place:
    ldy #48
-
    sec
    lda decimal_work
    sbc decimal_lo,x
    pha
    lda decimal_work+1
    sbc decimal_hi,x
    bcc +
    sta decimal_work+1
    pla
    sta decimal_work
    iny
    bne -
+
    pla
    tya
    sta digits4,x
    inx
    cpx #3
    bne decimal_place
    lda decimal_work
    ora #48
    sta digits4+3
    ldx #0
-
    lda digits4,x
    cmp #48
    bne +
    lda #32
    sta digits4,x
    inx
    cpx #3
    bcc -
+
    rts
level_step:
    lda gear_level
    lsr
    lsr
    lsr
    sta item_step
    rts

; A mythic has five stats, so its level goes on the shorter name row.
tip_numbers:
    jsr compare_worn
    lda gear_level
    clc
    adc #1
    jsr two_digits
shop_level_text:
    cpx #48
    bne +
    tax
    lda #32
+
    stx level_label+6
    sta level_label+7
    ldy item_rank
    cpy #5
    bne shop_stat_level
    ldx #7
-
    lda level_label,x
    sta tip_name+32,x
    dex
    bpl -
    bmi shop_quote
shop_stat_level:
    ldx #7
-
    lda level_label,x
    sta tip_line+24,x
    dex
    bpl -
shop_quote:
    lda tip
    ldx tip_side
    cpx #1
    bne price_sell
    jsr buy_price
    jmp draw_quote
price_sell:
    jsr sale_price
draw_quote:
    jsr decimal4
    ldy #7
    ldx #3
-
    lda digits4,x
    cmp #32
    beq +
    sta quote_text,y
    dey
    dex
    bpl -
+
    ldx tip_side
    lda verb_end,x
    tax
-
    lda shop_verbs,x
    sta quote_text,y
    dey
    dex
    bmi quote_pad
    lda shop_verbs,x
    cmp #32
    bne -
quote_pad:
    tya
    bmi quote_copy
    lda #32
-
    sta quote_text,y
    dey
    bpl -
quote_copy:
    ldx #12
-
    lda quote_text,x
    sta tip_power+19,x
    lda #7
    sta tip_power+$9400+19,x
    dex
    bpl -
    rts
level_label: !scr "level   "
verb_end: !byte 12,3,8
shop_verbs: !scr "buy sell val "
quote_text: !scr "         gold"

; A hover can change level or switch from the shop counter to the
; bag without changing the gear template. Include both in the key.
quote_side:
    ldx #0
    ldy panel
    cpy #6
    beq quote_shop
    ldy fitting
    beq +
    ldx #2
    rts
quote_shop:
    inx
    ldy ui_x
    cpy #16
    bcc +
    inx
+
    rts
power_base: !byte 0,1,3,1,1,1,2,1,6,1,1
power_digit: !byte 0,7,8,8,7,7,7,16,7,0,0
apply_power:
    ldx item_type
    cmp #6
    bne +
    lda power_base,x
    jmp scale_power
+
    ; Compare actual capacity. A high-level legendary can beat a
    ; low-level mythic even though it has the lower rarity index.
    jsr ward_index
    tax
    lda ward_values,x
    ldx #0
    beq compare_power
scale_power:
    clc
    adc item_step
compare_power:
    cmp power,x
    bcc +
    sta power,x
+
    rts
; Y is the stat channel (0 HP or 1 MP). All restores saturate.
restore_stat:
    clc
    adc health,y
    cmp max_hp,y
    bcc +
    lda max_hp,y
+
    sta health,y
    rts
haste_interval:
    ldx power+7
    beq +
    lsr
    sec
    sbc power+7
    bcc haste_min
    adc #0
    cmp #2
    bcs +
haste_min:
    lda #2
+
    rts
unique_tip:
    ldx item_type
    ldy power_digit,x
    beq no_digit
    lda power_base,x
    clc
    adc item_step
    cpx #7
    bne +
    sec
    sbc #1
+
    ora #48
    sta tip_power,y
no_digit:
    rts
unique_badge:
    and #15
    tax
    ldy power_digit,x
    beq no_digit
    lda power,x
    cpx #7
    bne +
    sec
    sbc #1
+
    ora #48
    sta tip_name,y
+
    rts
