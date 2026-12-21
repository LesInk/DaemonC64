shop_click:
    lda ui_y
    cmp #16
    bcc +
    jmp leave_town
+
    cmp #15
    bne +
    jmp sell_item
+
    cmp #14
    beq buy_potion
    cmp #13
    bne +
    jmp buy_scroll
+
    sec
    sbc #2
    cmp #11
    bcc +
    rts
+
    tax
    lda slot_type,x
    sta shop_kind
    lda #5
    jsr can_pay
    bcc trade_error
    lda shop_kind
    jsr bag_add
    bcs trade_error
    lda #5
    bne pay
buy_potion:
    lda #2
    jsr can_pay
    bcc trade_error
    ldx #0
    lda ui_x
    cmp #8
    bcc +
    inx
+
    lda potions,x
    cmp #4
    bcs trade_error
    inc potions,x
    jsr potion_digits
    lda #2
pay:
    sta shop_kind
    lda gold
    sec
    sbc shop_kind
    sta gold
    bcs shop_redraw
    lda gold+1
    bne +
    dec gold+2
+
    dec gold+1
shop_redraw:
    jmp redraw
shop_kind: !byte 0
can_pay:
    ldx gold+2
    bne +
    ldx gold+1
    bne +
    sta shop_price
    lda gold
    cmp shop_price
    rts
+
    sec
    rts
shop_price: !byte 0
trade_error:
    jmp deny
sell_item:
    lda held
    beq trade_error
    lda #3
    jsr credit
    ldx origin
    lda #0
    sta pack,x
    jmp commit_item
leave_town:
    jsr town_return
    lda town_ready
    bne +
    lda #1
    sta must_generate
+
    lda #0
    jmp panel_open
must_generate: !byte 0
shop_done:
    rts

; A drop is allowed only on an uncovered, vacant footprint. Leave
; stairs, other treasure, occupied tiles and the solid rim untouched.
drop_held:
    ldx held
    beq shop_done
    lda ui_x
    clc
    adc coarse_x
    sta gx
    lda ui_y
    clc
    adc coarse_y
    sta gy
    tax
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    ldy gx
    lda (srcptr),y
    bne trade_error
    lda held
    and #15
    cmp #1
    beq check_large
    cmp #6
    bne drop_ready
check_large:
    lda ui_y
    cmp #17
    bcs trade_error
    lda ui_x
    cmp #31
    bcs trade_error
    iny
    lda (srcptr),y
    bne trade_error
    tya
    ora #128
    tay
    lda (srcptr),y
    bne trade_error
    dey
    lda (srcptr),y
    beq +
    jmp trade_error
+
drop_ready:
    lda held
    jsr gear_tile
    jsr place_item
    ldx origin
    lda #0
    sta pack,x
    jmp commit_item
trade_end:
