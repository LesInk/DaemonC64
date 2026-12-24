shop_click:
    lda ui_y
    cmp #16
    bcc +
    jmp leave_town
+
    cmp #15
    bne +
    lda #2
    jmp confirm_action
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
    jsr can_pay_word
    bcc trade_error
    lda shop_kind
    jsr bag_add
    bcs trade_error
    jmp pay_quote
buy_potion:
    lda potion_price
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
    lda potion_price
pay:
    sta shop_price
    ldy #0
    sty shop_price+1
pay_quote:
    lda gold
    sec
    sbc shop_price
    sta gold
    lda gold+1
    sbc shop_price+1
    sta gold+1
    bcs shop_redraw
    dec gold+2
shop_redraw:
    jmp redraw
shop_kind: !byte 0
can_pay:
    ldy #0
can_pay_word:
    sta shop_price
    sty shop_price+1
    lda gold
    cmp shop_price
    lda gold+1
    sbc shop_price+1
    lda gold+2
    sbc #0
    rts
shop_price: !word 0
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
    jsr dungeon_score
    lda fallen
    beq +
    jmp return_from_death
+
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
    dec $01
    jsr remember_drop
    inc $01
    ldx origin
    lda #0
    sta pack,x
    sta levels,x
    jmp commit_item
drop_bad:
    jmp deny
; A confirmed bulk sale touches only the sixteen bag records. No
; equipment changes, so avoid a stat rebuild after every sale.
sell_bag:
    ldx #26
-
    lda pack,x
    beq +
    stx origin
    ldy levels,x
    sty gear_level
    jsr sale_price
    jsr credit
    ldx origin
    lda #0
    sta pack,x
    sta levels,x
+
    dex
    cpx #11
    bcs -
    jmp open_counter

!source "src/engine/elite-attacks.asm"
!source "src/engine/shield.asm"
!source "src/engine/blast.asm"
trade_end:
