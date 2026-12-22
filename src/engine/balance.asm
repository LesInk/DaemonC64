; Floor bands run 1-4, 5-8, 9-12 and 13-16. Handlers run with
; I/O hidden. Damage arrays are indexed by the current band.
harm_band: !byte 0
physical_small: !byte 1,2,3,4
physical_med:   !byte 2,3,5,7
physical_large: !byte 5,7,10,13
fire_ball:      !byte 4,6,9,12
cone_damage:      !byte 3,4,6,8
fire_floor:     !byte 4,5,7,9

; Total reduction includes the unique powers. Round the minimum hit
; upward. Even the best equipment still leaves a reason to dodge.
physical_min: !for n,0,20 { !byte (n*4+9)/10 }
fire_min:     !for n,0,20 { !byte (n*3+9)/10 }
hurt_player:
    ldy #PHYSICAL
    sty incoming_type
    ldy harm_band
    cmp #2
    bcc small_attack
    beq medium_attack
    lda physical_large,y
    bne reduce_physical
small_attack:
    lda physical_small,y
    bne reduce_physical
medium_attack:
    lda physical_med,y
reduce_physical:
    ldy shield_clock
    cpy #16
    bne +
    jmp use_block
+
    tay
    sec
    sbc armor_rating
    bcc min_physical
    sbc power+5
    bcc min_physical
    cmp physical_min,y
    bcs apply_damage
min_physical:
    lda physical_min,y
    bne apply_damage
hurt_fire:
    ldy harm_band
    cmp #3
    beq cone_harm
    cmp #4
    bne reduce_fire
    lda fire_ball,y
    bne reduce_fire
cone_harm:
    lda depth
    cmp #DEPTH_COUNT
    bne +
    lda #10
    bne reduce_fire
+
    lda cone_damage,y
reduce_fire:
    tay
    sec
    sbc fire_res
    bcc min_fire
    sbc power+6
    bcc min_fire
    cmp fire_min,y
    bcs apply_damage
min_fire:
    lda fire_min,y
apply_damage:
    jmp protect

; Ward capacity is separate from the tier index used to select powers.
ward_values: !byte 0,0,0,0,12,16,20,24,16,20,26,32
ward_index:
    cmp #5
    bne +
    lda #8
+
    clc
    adc item_step
    rts

potion_price: !byte 2
scroll_price: !byte 3
delay_twin:
    dec shot_life,x
    bmi +
    lda ranges+1
    sta shot_life,x
+
    rts

; Negative turn counters $fe/$ff skip two/one scheduled turns.
; Leave the dragon double strike sentinel ($80) distinct.
apply_control:
    cpy #4
    bcc +
    lda #$ff
    cpy #5
    bne set_control
    lda #$fe
set_control:
    sta enemy_phase,x
+
    rts
stock_depth: !byte 0
prepare_shop:
    lda depth
    asl
    sta potion_price
    asl
    sec
    sbc #1
    sta scroll_price
    jsr two_digits
    stx ui_labels+7*14+9
    sta ui_labels+7*14+10
    lda potion_price
    jsr two_digits
    stx ui_labels+8*14+4
    sta ui_labels+8*14+5
    stx ui_labels+8*14+11
    sta ui_labels+8*14+12
    lda depth
    cmp stock_depth
    beq +
    sta stock_depth
    jsr roll_stock
+
    rts
