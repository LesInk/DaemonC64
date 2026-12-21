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
    lda gear_level
    and #$18
    asl
    ora slot_type,x
    rts
buy_price:
    ; Common to rare stock, one tier every eight levels. Sale quotes
    ; recover the rarity premium, but only half the level premium.
    lda gear_level
    and #$18
    clc
    adc gear_level
    asl
    adc #5
    rts
sale_price:
    and #$70
    clc
    adc gear_level
    adc #3
    rts
level_step:
    lda gear_level
    lsr
    lsr
    lsr
    sta item_step
    rts

; Outside town the item level is a compact suffix. The shop spells
; out LEVEL and keeps the gold price on the next row in a separate ink.
; A mythic has five stats, so its level goes on the shorter name row.
tip_numbers:
    lda gear_level
    clc
    adc #1
    jsr two_digits
    ldy tip_side
    bne shop_level_text
    ldy item_rank
    cpy #5
    bne +
    stx tip_name+38
    sta tip_name+39
    lda #12
    sta tip_name+37
    rts
+
    stx tip_line+30
    sta tip_line+31
    lda #12
    sta tip_line+29
    rts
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
    lda tip_side
    cmp #1
    bne price_sell
    jsr buy_price
    bne draw_quote
price_sell:
    lda tip
    jsr sale_price
draw_quote:
    ; Fill a 13-character field from the right. Suppress leading
    ; zeroes without hiding the middle zero in a three-digit price.
    ldy #6
    cmp #100
    bcc +
    sbc #100
    jsr two_digits
    sta quote_text+7
    stx quote_text+6
    lda #49
    sta quote_text+5
    ldy #4
    bne quote_verb
+
    jsr two_digits
    sta quote_text+7
    cpx #48
    beq quote_verb
    stx quote_text+6
    dey
quote_verb:
    ldx #3
    lda tip_side
    cmp #1
    beq quote_letter
    ldx #8
quote_letter:
    lda shop_verbs,x
    sta quote_text,y
    dey
    dex
    bmi quote_pad
    cpx #3
    bne quote_letter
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
shop_verbs: !scr "buy sell "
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
    ldx #0
scale_power:
    clc
    adc item_step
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
