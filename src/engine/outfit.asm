; Compose UI rows in ordinary RAM before touching either VIC plane.
; With one sheet exposed a_restore_row fills the uncovered half here.
; A full overlay skips the dungeon read entirely. Every visible cell
; gets its final value once, even on a buy, sale or equipment change.
row_chars: !fill 33,0
row_inks: !fill 33,0
stage_row:
    lda dstptr
    sta+1 screen_row
    sta+1 color_row
    lda dstptr+1
    sta+1 screen_row+1
    lda map_a+1
    sta+1 color_row+1
    lda #<row_chars
    sta dstptr
    lda #>row_chars
    sta dstptr+1
    lda #<row_inks
    sta map_a
    lda #>row_inks
    sta map_a+1
    ldx row_index
    rts
publish_row:
    ldy #32
-
    lda row_chars,y
    sta (screen_row),y
    lda row_inks,y
    sta (color_row),y
    dey
    bpl -
    rts

; One source of truth for both hit testing and 2x2 icon positions.
; Weapon, bow, rings, amulet, armor, shield, head, legs, belt, feet.
outfit_x: !byte 1,13,4,10,10,7,4,7,7,7,7
outfit_y: !byte 4,4,6, 6, 2,4,4,2,8,6,10
sleeves: !byte 128,130,130,132,134
outline: !byte 184,186,188,190,190,190,190,190,190,192
outfit_probe:
    ldx #10
-
    lda ui_x
    sec
    sbc outfit_x,x
    cmp #2
    bcs +
    lda ui_y
    sec
    sbc outfit_y,x
    cmp #2
    bcc outfit_return
+
    dex
    bpl -
outfit_return:
    rts
outfit_row:
    ; Paired contour glyphs bracket the central column of equipment.
    ldy #6
    lda outline-2,x
    sta (dstptr),y
    clc
    adc #1
    ldy #9
    sta (dstptr),y
    cpx #4
    bcc outfit_slots
    cpx #9
    bcs outfit_slots
    lda sleeves-4,x
    ldy #3
    sta (dstptr),y
    clc
    adc #1
    ldy #12
    sta (dstptr),y
outfit_slots:
    ldx #10
-
    lda ui_line
    sec
    sbc outfit_y,x
    cmp #2
    bcs +
    asl
    sta ui_part
    stx ui_index
    ldy outfit_x,x
    jsr bag_icon
    ldx ui_index
+
    dex
    bpl -
    rts

; Town always retains both halves. C can switch to the character
; sheet without relinquishing the suspended world or a portal trip.
fitting_title: !scr "shop   c counter   shift sell   1-6 pick"
fitting: !byte 0
shift_right: !byte 0
back_to_shop:
    lda #0
    sta fitting
    jmp open_counter
shop_controls:
    lda panel_keys
    and #1
    beq shop_skills
    ldx fitting
    bne back_to_shop
    sta fitting
    lda #3
    jmp panel_open
shift_active:
    lda walk_keys
    and #128
    ora shift_right
    rts
item_click:
    lda panel
    cmp #6
    bne fitting_sale
    cpx #11
    bcs check_shift
    bcc item_normal
fitting_sale:
    lda fitting
    beq item_normal
check_shift:
    lda held
    bne item_normal
    jsr shift_active
    beq item_normal
    lda pack,x
    beq item_normal
    sta held
    stx origin
    jmp sell_item
item_normal:
    jmp select_item

; Reuse gameplay hit boxes, cost labels and selection highlights, but
; never send a shop click to targeting, movement or the map.
shop_skills:
    ldx walk_pick
    beq +
    jsr mouse_select
    lda #0
    sta walk_pick
    lda tip
    bne +
    lda panel
    jsr panel_header
+
    lda mouse_y
    cmp #160
    bcc shop_mouse
    jsr mouse_hit
    cmp #1
    bcc shop_mouse
    cmp #7
    bcc shop_skill
shop_mouse:
    jmp ui_mouse
shop_skill:
    sta mouse_target
    tax
    lda mouse_click
    beq +
    jsr mouse_select
+
    lda repaint
    bne skill_return
    lda mouse_target
    ora #$b0
    cmp tip
    beq skill_return
    sta tip
    jsr restore_tips
    lda mouse_target
    jsr hud_message
    ldx mouse_target
    lda skill_damage-1,x
    jsr two_digits
    stx $4419
    sta $441a
    ldx #19
-
    lda shop_detail,x
    cpx #5
    beq +
    cpx #6
    beq +
    sta $4414,x
+
    dex
    bpl -
    ldx mouse_target
    lda walk_count-1,x
    ora #48
    sta $441c
    lda skill_offset-1,x
    tax
    ldy #0
-
    lda skill_detail,x
    sta $441e,y
    inx
    iny
    cpy #10
    bcc -
skill_return:
    rts
shop_detail: !scr " dmg 00x0           "
skill_offset: !byte 0,10,20,30,40,50
skill_detail:
    !scr "aimed bolt","twin shot ","wide fan  "
    !scr "guard .5s ","ice 1s    ","stun ring "
