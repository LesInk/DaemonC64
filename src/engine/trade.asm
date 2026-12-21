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
    jsr shop_level
    jsr shop_item
    sta shop_kind
    jsr buy_price
    jsr can_pay
    bcc trade_error
    lda shop_kind
    jsr bag_add
    bcs trade_error
    jsr buy_price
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
    ldx origin
    ldy levels,x
    sty gear_level
    jsr sale_price
    jsr credit
    ldx origin
    lda #0
    sta pack,x
    sta levels,x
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
    lda ui_y
    cmp #17
    bcs drop_bad
    lda ui_x
    cmp #31
    bcs drop_bad
    jsr box_free
    bne drop_bad
    ldx origin
    lda levels,x
    sta gear_level
    lda held
    ora #128
    jsr place_item
    ldx origin
    lda #0
    sta pack,x
    sta levels,x
    jmp commit_item
drop_bad:
    jmp deny
trade_end:
