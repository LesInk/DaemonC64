; The left and right sheets are independent bits. Options, confirmation
; and the town counter are modal. All these states freeze the simulation.
panel_input:
    lda repaint
    bpl +
    rts
+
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
    ; Wait for the map to restore all playfield rows before opening.
    sta deferred_menu
    lda #2
    jmp change_map
panel_block:
    rts
deferred_menu: !byte 0
panel_check_menu:
    lda panel
    cmp #7
    bcc +
    jmp special_input
+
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
    bne +
    rts
+
    lda mouse_right
    beq +
    jmp release_item
+
    jsr ui_probe
    lda mouse_click
    bne ui_click
    lda repaint
    beq +
    rts
+
    cpx #255
    beq no_hover
    cpx #11
    bcs inspect_slot
    lda panel
    cmp #6
    bne inspect_slot
    lda slot_type,x
    bne show_hover
inspect_slot:
    lda pack,x
    bne show_hover
    cpx #11
    bcs no_hover
    txa
    ora #128
    bne show_hover
no_hover:
    lda panel
    cmp #4
    bcs no_icon
    jsr badge_hint
    jmp show_hover
no_icon:
    lda #0
show_hover:
    jmp inspect
ui_click:
    lda ui_y
    bmi ui_return
    lda panel
    cmp #4
    bcc select_slot
    cmp #6
    bcc ui_options
    lda ui_x
    cmp #16
    bcs select_slot
    jmp shop_click
ui_options:
    jmp menu_click
select_slot:
    lda panel
    and #1
    beq +
    lda ui_y
    cmp #17
    bne +
    lda ui_x
    cmp #16
    bcs +
    jmp start_edit
+
    cpx #255
    beq check_drop
    jmp select_item
check_drop:
    lda panel
    cmp #3
    bcs ui_return
    lda ui_x
    cmp #16
    lda #1
    adc #0
    and panel
    bne ui_return
    jmp drop_held
ui_return:
    rts

; Both halves share the same 4-column layout and mouse hit boxes.
; The shop retains its 11 single-line purchase buttons.
ui_probe:
    ldx #255
    stx ui_y
    lda mouse_x
    sec
    sbc #31
    tay
    lda mouse_x+1
    sbc #0
    bne ui_return
    tya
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
    beq +
    cmp #4
    bcs ui_return
+
    lda ui_y
    sec
    sbc #2
    cmp #12
    bcs ui_return
    tay
    lda ui_x
    cmp #16
    bcs right_probe
    lda panel
    cmp #6
    beq shop_probe
    and #1
    beq ui_return
    lda #0
    jsr grid_slot
    cpx #11
    bcc ui_return
    ldx #255
    rts
shop_probe:
    cpy #11
    bcs ui_return
    tya
    tax
    rts
right_probe:
    lda panel
    and #2
    beq ui_return
    lda #11
grid_slot:
    clc
    adc grid_offsets,y
    sta g_tmp
    lda ui_x
    and #15
    lsr
    lsr
    clc
    adc g_tmp
    tax
    rts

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
    jsr cancel_tip
    lda #0
    sta tip_rows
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

; The UI now has dedicated glyphs. Both halves can be painted directly.
panel_tick:
    lda repaint
    bpl normal_paint
    ; Spread a restart, a full stat pass, liquid scales and the two
    ; overlay rows across separate frames. Ignore clicks between phases.
    cmp #255
    bne +
    lda #128
    sta repaint
    rts
+
    cmp #128
    bne +
    inc repaint
    jmp recalc
+
    jsr refresh_scales
    jmp redraw
normal_paint:
    cmp #0
    bne +
    rts
+
    lda repaint
    cmp #19
    bcc draw_rows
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
    jsr paint_row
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
paint_row:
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
    cmp #7
    bcc +
    jmp special_row
+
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
    lda panel
    cmp #6
    bne ui_next
    jmp shop_frame
ui_next:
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
    lda panel
    cmp #6
    bne character_grid
    cpx #13
    bcs shop_bottom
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
    lda slot_type,x
    ora #64
    ldy #12
    sta (dstptr),y
equip_blank:
    rts
shop_bottom:
    lda shop_labels-13,x
    jmp ui_label
shop_labels: !byte 7,8,5,6,10
ui_index: !byte 0
character_grid:
    cpx #11
    bcc grid_cells
    jmp character_stats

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
    bcc grid_cells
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
grid_cells:
    dex
    dex
    lda grid_parts,x
    bmi inv_done
    sta ui_part
    lda grid_offsets,x
    ldy ui_side
    beq +
    clc
    adc #11
+
    sta ui_index
    iny
inv_repeat:
    ldx ui_index
    cpy #16
    bcs bag_icon
    cpx #11
    bcs inv_done
bag_icon:
    lda pack,x
    beq slot_empty
    jsr gear_color
    sta ui_ink
    ldx ui_index
    lda pack,x
    and #15
    bne large_icon
slot_empty:
    lda #11
    sta ui_ink
    cpy #16
    bcc silhouette
    lda #194
    sta (dstptr),y
    iny
    sta (dstptr),y
    jmp next_icon
silhouette:
    lda slot_type,x
large_icon:
    asl
    asl
    clc
    adc #192
    adc ui_part
    sta (dstptr),y
    tax
    lda ui_ink
    sta (map_a),y
    iny
    sta (map_a),y
    inx
    txa
    sta (dstptr),y
next_icon:
    inc ui_index
    iny
    iny
    iny
    tya
    and #15
    cmp #1
    bne inv_repeat
    rts
grid_offsets: !byte 0,0,0,4,4,4,8,8,8,12,12,12
grid_parts: !byte 0,2,255,0,2,255,0,2,255,0,2,255
ui_part: !byte 0
ui_ink: !byte 0

; Leave two rows above the slots for inspection, and show derived
; ratings and both potion counts below the equipment silhouettes.
character_stats:
    cpx #16
    bcc +
    beq paint_potions
    jmp level_button
paint_potions:
    ldy #2
    lda #118
    sta (dstptr),y
    lda #2
    sta (map_a),y
    ldy #9
    lda #123
    sta (dstptr),y
    lda #14
    sta (map_a),y
    lda potions
    ora #48
    ldy #4
    sta (dstptr),y
    lda potions+1
    ora #48
    ldy #11
    sta (dstptr),y
    rts
+
    lda char_lines-11,x
    tax
    ldy #1
-
    lda stat_text,x
    sta (dstptr),y
    inx
    iny
    cpy #15
    bcc -
    ldx ui_line
    lda stat_l-11,x
    tax
    lda strength,x
    ldy #6
    jsr stat_value
    ldx ui_line
    lda stat_r-11,x
    tax
    lda strength,x
    ldy #14
stat_value:
    ; Up to 96 permanent points plus the equipped bonuses.
    cmp #100
    bcc +
    sbc #100
    pha
    dey
    dey
    lda #49
    sta (dstptr),y
    iny
    iny
    pla
+
    jsr two_digits
    sta (dstptr),y
    dey
    txa
    sta (dstptr),y
    rts
char_lines: !byte 0,14,28,42,56
stat_l: !byte 0,2,5,6,4
stat_r: !byte 1,3,7,spell_bonus-strength,hp_recovery-strength
stat_text:
    !scr "str 00  int 00","dex 00  con 00","mel 00  def 00"
    !scr "bow 00  spl 00","fir 00  reg 00"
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
    !word title,char_title,bag_title,swap_title,settings_title,confirm_title,shop_title,edit_title,win_title
char_title: !scr "select gear   drop on the exposed floor "
bag_title: !scr "select loot   drop on the exposed floor "
swap_title: !scr "click to swap   right click to cancel   "
settings_title: !scr "options                   esc to return "
confirm_title: !scr "restart will erase this adventure       "
shop_title: !scr "shop    gear 5g    scroll 3g    esc menu"
panels_end:
