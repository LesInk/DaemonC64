; The left and right sheets are independent bits. Options, confirmation
; and the town counter are modal. All these states freeze the simulation.
panel_input:
    lda a_mode
    ora generating
    beq +
    rts
+
    lda map_mode
    beq panel_check_menu
    cmp #1
    bne panel_block
    lda panel_keys
    and #4
    beq panel_block
    ; The atlas and sheets share scratch space. Let the atlas restore
    ; its borrowed font before entering the menu.
    sta deferred_menu
    lda #2
    jmp change_map
panel_block:
    rts
deferred_menu: !byte 0
panel_check_menu:
    lda panel_keys
    ora deferred_menu
    ldx #0
    stx deferred_menu
    and #4
    beq check_sheet
    lda panel
    cmp #5
    beq escape_confirm
    cmp #4
    beq escape_resume
    sta panel_back
escape_confirm:
    lda #4
    jmp panel_open
escape_resume:
    lda panel_back
    jmp panel_open
check_sheet:
    lda panel
    cmp #4
    bcs ui_mouse
    lda panel_keys
    and #3
    beq ui_mouse
    eor panel
    jmp panel_open
ui_mouse:
    lda panel
    beq ui_return
    lda mouse_right
    beq +
    jmp release_item
+
    lda mouse_click
    beq ui_return
    lda mouse_x
    sec
    sbc #31
    tax
    lda mouse_x+1
    sbc #0
    bne ui_return
    txa
    lsr
    lsr
    lsr
    sta ui_x
    lda mouse_y
    sec
    sbc #16
    cmp #144
    bcs ui_return
    lsr
    lsr
    lsr
    sta ui_y
    lda panel
    cmp #6
    bcs ui_sheet
    cmp #4
    bcc ui_sheet
    jmp menu_click
ui_return:
    rts
ui_sheet:
    lda ui_x
    cmp #16
    bcs ui_right
    lda panel
    cmp #6
    bne +
    jmp shop_click
+
    and #1
    beq ui_drop
    lda ui_y
    sec
    sbc #2
    cmp #11
    bcs ui_return
    tax
    jmp select_item
ui_drop:
    jmp drop_held
ui_right:
    lda panel
    and #2
    beq ui_drop
    lda ui_y
    sec
    sbc #2
    cmp #12
    bcs ui_return
    ldx #11
-
    cmp #3
    bcc +
    sbc #3
    inx
    inx
    inx
    inx
    bne -
+
    stx g_tmp
    lda ui_x
    and #15
    lsr
    lsr
    clc
    adc g_tmp
    tax
    jmp select_item

panel_open:
    sta panel
    jsr panel_header
    lda #0
    sta grid_fx_enable
    sta grid_fx_msb
    sta mouse_fire
    sta walk_auto
    sta walk_cast
    sta walk_move
    sta walk_pick
    sta walk_tap
    sta hud_time
    lda #255
    sta hud_target
    lda panel
    beq release_redraw
    cmp #4
    bcc redraw
release_redraw:
    jsr release_item
redraw:
    lda #1
    sta repaint
    rts
release_item:
    lda #0
    sta held
    lda #$5f
    sta $43f8
    sta $47f8
    lda #1
    sta $d027
    rts

; Temporarily replace unused pair codes with the header alphabet and
; inventory icons. Copy at most one page per frame. The normal character
; images used by the exposed half are all above code 95.
panel_tick:
    lda repaint
    bpl normal_paint
    lda #1
    sta repaint
    rts
normal_paint:
    cmp #0
    bne +
    rts
+
    lda panel
    beq panel_restore
    lda font_live
    cmp #3
    bcc +
    jmp draw_rows
+
    tax
    inc font_live
    cpx #2
    beq font_art
    txa
    ora #$48
    sta font_src+2
    sta font_dst+2
    txa
    ora #$c0
    sta font_save+2
    txa
    ora #$70
    sta font_rom+2
    ldx #0
font_src:
    lda $4800,x
font_save:
    sta $c000,x
font_rom:
    lda $7000,x
font_dst:
    sta $4800,x
    inx
    bne font_src
    ; The empty floor must stay blank, including the side gutters.
    ldx #7
    lda #0
-
    sta $4800,x
    dex
    bpl -
    rts
font_art:
    ldx #0
-
    lda $4a00,x
    sta $c200,x
    lda ui_art,x
    sta $4a00,x
    inx
    cpx #ui_art_end-ui_art
    bne -
    rts
panel_restore:
    ; Restore the original font only after the last overlay row is gone.
    lda repaint
    cmp #19
    bcc draw_rows
    lda font_live
    beq panel_done
    dec font_live
    ldx font_live
    txa
    ora #$c0
    sta restore_src+2
    txa
    ora #$48
    sta restore_dst+2
    ldx #0
    lda font_live
    cmp #2
    bne restore_src

    ; The third page has fewer bytes. Restore just its low offsets.
    ldx #ui_art_end-ui_art
-
    dex
    lda $c200,x
    sta $4a00,x
    cpx #0
    bne -
    rts
restore_src:
    lda $c000,x
restore_dst:
    sta $4800,x
    inx
    bne restore_src
    rts
panel_done:
    lda #0
    sta repaint
    lda must_generate
    beq +
    lda #0
    sta must_generate
    jmp begin_floor
+
    rts
draw_rows:
    lda #2
    sta ui_batch
ui_row:
    ldx repaint
    dex
    stx ui_line
    jsr a_restore_row
    lda panel
    beq ui_next
    ldy #32
    lda #0
    sta (dstptr),y
    lda panel
    cmp #4
    bcc sheet_row
    cmp #6
    beq sheet_row
    jsr options_row
    jmp ui_next
sheet_row:
    lda panel
    cmp #6
    beq left_row
    and #1
    beq +
left_row:
    jsr equipment_row
+
    lda panel
    and #2
    beq ui_next
    jsr inventory_row
ui_next:
    inc repaint
    lda repaint
    cmp #19
    bcc +
    lda panel
    beq ui_finished
    jmp panel_done
+
    dec ui_batch
    bne ui_row
ui_finished:
    rts
ui_batch: !byte 0

; Fill a 16-column band in playfield coordinates. The world row reader
; already set dstptr to the screen and map_a to the matching color row.
clear_half:
    sty ui_side
    ldx #16
-
    lda #32
    sta (dstptr),y
    lda #12
    sta (map_a),y
    iny
    dex
    bne -
    rts
ui_label:
    ; A selects one of the 14-character lines in panel-data.
    sta g_tmp
    asl
    asl
    asl
    sec
    sbc g_tmp
    asl
    tax
    ldy ui_side
    iny
    lda #14
    sta ui_len
-
    lda ui_labels,x
    sta (dstptr),y
    lda #3
    sta (map_a),y
    inx
    iny
    dec ui_len
    bne -
    rts
ui_len: !byte 0
equipment_row:
    ldy #0
    jsr clear_half
    ldx ui_line
    cpx #1
    bcc equip_blank
    bne +
    lda #0
    ldx panel
    cpx #6
    bne ui_label
    lda #2
    bne ui_label
+
    cpx #13
    bcs equip_bottom
    dex
    dex
    stx ui_index
    txa
    asl
    asl
    asl
    tax
    ldy #2
-
    lda item_names,x
    sta (dstptr),y
    inx
    iny
    cpy #10
    bne -
    ldx ui_index
    lda panel
    cmp #6
    bne equipped
    lda slot_type,x
    jmp equip_icon
equipped:
    lda pack,x
equip_icon:
    ldy #12
    jmp draw_icon
equip_bottom:
    lda panel
    cmp #6
    beq shop_bottom
    cpx #14
    bne equip_blank
    lda #3
    jsr ui_label
    lda attack_rating
    ora #48
    ldy #6
    sta (dstptr),y
    lda armor_rating
    ora #48
    ldy #13
    sta (dstptr),y
equip_blank:
    rts
shop_bottom:
    lda shop_labels-13,x
    jmp ui_label
shop_labels: !byte 7,8,5,6,10
ui_index: !byte 0
draw_icon:
    tax
    beq empty_icon
    ora #64
    sta (dstptr),y
    lda item_ink,x
    sta (map_a),y
    rts
empty_icon:
    lda #83
    sta (dstptr),y
    rts

inventory_row:
    ldy #16
    jsr clear_half
    ldx ui_line
    beq inv_done
    cpx #1
    bne +
    lda #1
    jmp ui_label
+
    cpx #14
    bcc inv_cells
    cpx #15
    beq inv_money
    cpx #17
    bne inv_done
    lda panel
    cmp #6
    beq inv_done
    lda #9
    jmp ui_label
inv_money:
    lda #4
    jsr ui_label
    jmp print_gold
inv_done:
    rts
inv_cells:
    dex
    dex
    lda grid_offsets,x
    sta ui_index
    lda grid_parts,x
    sta ui_part
    ldy #16
inv_repeat:
    ldx ui_part
    lda grid_chars,x
    sta (dstptr),y
    iny
    lda grid_chars+1,x
    sta (dstptr),y
    cpx #3
    bne +
    ldx ui_index
    lda bag,x
    jsr draw_icon
+
    inc ui_index
    ldx ui_part
    iny
    lda grid_chars+2,x
    sta (dstptr),y
    iny
    iny
    cpy #32
    bcc inv_repeat
    rts
grid_chars: !byte 75,76,77,78,32,79,80,81,82
grid_offsets: !byte 0,0,0,4,4,4,8,8,8,12,12,12
grid_parts: !byte 0,3,6,0,3,6,0,3,6,0,3,6
ui_part: !byte 0

options_row:
    ldy #0
    jsr clear_half
    ldy #16
    jsr clear_half
    ldx ui_line
    lda panel
    cmp #5
    beq confirm_row
    lda menu_parts,x
    bmi menu_empty
    jmp menu_paint
confirm_row:
    lda confirm_parts,x
    bmi menu_empty
menu_paint:
    ; 0..7 are center content rows, 8 and 9 are the raised edges.
    cmp #8
    bcs menu_edge
    cmp #5
    bne +
    ldx panel
    cpx #5
    bne +
    lda #8
+
    sta ui_part
    asl
    asl
    asl
    asl
    tax
    ldy #8
-
    lda menu_text,x
    sta (dstptr),y
    lda #1
    sta (map_a),y
    inx
    iny
    cpy #24
    bne -
    ldx ui_part
    cpx #1
    beq menu_value
    cpx #2
    beq menu_check1
    cpx #3
    beq menu_check2
    cpx #6
    beq menu_empty
    cpx #0
    beq menu_empty
menu_sides:
    ldy #7
    lda #78
    sta (dstptr),y
    ldy #24
    lda #79
    sta (dstptr),y
menu_empty:
    rts
menu_value:
    lda master
    ldx #32
    cmp #10
    bcc +
    sbc #10
    ldx #49
+
    ldy #19
    sta g_tmp
    txa
    sta (dstptr),y
    iny
    lda g_tmp
    ora #48
    sta (dstptr),y
    jmp menu_sides
menu_check1:
    lda music_on
    jmp menu_check
menu_check2:
    lda smooth
menu_check:
    beq menu_sides
    lda #24
    ldy #10
    sta (dstptr),y
    jmp menu_sides
menu_edge:
    sec
    sbc #8
    tax
    ldy #7
    lda menu_l,x
    sta (dstptr),y
    iny
-
    lda menu_mid,x
    sta (dstptr),y
    lda #3
    sta (map_a),y
    iny
    cpy #24
    bne -
    lda menu_r,x
    sta (dstptr),y
    rts
menu_l: !byte 75,80
menu_mid: !byte 76,81
menu_r: !byte 77,82
menu_parts: !byte -1,0,8,1,9,8,2,9,8,3,9,8,4,9,8,5,9,-1
confirm_parts: !byte -1,-1,-1,-1,6,-1,8,7,9,8,5,9,-1,-1,-1,-1,-1,-1
menu_text:
    !scr "    settings    "," - volume     + "
    !scr " ( ) music      "," ( ) smooth pan "
    !scr "    restart     ","     resume     "
    !scr " are you sure?  ","  yes  restart  "
    !scr "     cancel     "

; Give modal screens their own instructions. The normal HUD is restored
; on close and immediately resumes tracking the object under the cursor.
panel_header:
    asl
    tax
    lda panel_titles,x
    sta map_b
    lda panel_titles+1,x
    sta map_b+1
    ldy #39
-
    lda (map_b),y
    sta $4400,y
    dey
    bpl -
    lda panel
    bne +
    jmp game_select
+
    rts
panel_titles:
    !word title,char_title,bag_title,swap_title,settings_title,confirm_title,shop_title
char_title: !scr "select gear   drop on the exposed floor "
bag_title: !scr "select loot   drop on the exposed floor "
swap_title: !scr "click to swap   right click to cancel   "
settings_title: !scr "options                   esc to return "
confirm_title: !scr "restart will erase this adventure       "
shop_title: !scr "buy on left   sell from bag   esc menu  "
panels_end:
