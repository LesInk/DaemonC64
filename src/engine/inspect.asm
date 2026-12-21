; The first line is the normal header. Only while inspecting a piece
; of gear, borrow one playfield row for stats and a second for powers or prices.
; Never replace world cells. Movement can continue below the overlay.
tip = $06c4
tip_rows = $06c5
tip_color = $06c6
tip_new = $06c7
tip_stat = $06c8
tip_col = $06c9
tip_icon = $06ca
tip_name = $4400
tip_line = $442b
tip_power = $4453

; $01..$6a = equipment, $80..8a = empty slot, $90..9a = status.
inspect:
    cmp #128
    bcs +
    cmp #0
    beq +
    jsr quote_side
    cpx tip_side
    bne quote_change
    ldy gear_level
    cpy tip_level
    beq +
quote_change:
    stx tip_side
    ldy gear_level
    sty tip_level
    jmp new_inspect
+
    cmp tip
    bne +
    rts
+
new_inspect:
    sta tip_new
    cmp #0
    bne new_tip
    jsr cancel_tip
restore_tips:
    ldx tip_rows
    beq tip_return
    dec tip_rows
    dex
    jsr paint_row
    jmp restore_tips
tip_return:
    rts
cancel_tip:
    lda tip
    beq tip_return
    lda #0
    sta tip
    lda #255
    sta hud_target
    lda panel
    jmp panel_header
new_tip:
    lda tip_new
    cmp #160
    bcc +
    jmp supply_tip
+
    cmp #128
    bcc +
    jmp simple_tip
+
    sta tip
    jsr gear_color
    ; A blue item remains blue in the grid, with light blue lettering
    ; so the small stats remain readable against the black dungeon.
    cmp #6
    bne +
    lda #14
+
    sta tip_color
    ldy #39
    lda #32
-
    sta tip_name,y
    dey
    bpl -
    ldy #31
-
    lda #32
    sta tip_line,y
    lda tip_color
    sta tip_line+$9400,y
    dey
    bpl -
    lda #0
    sta tip_col
    jsr level_step
    lda tip
    jsr unpack
write_mod:
    jsr stat_word
    lda mod_left
    beq mods_done
    jsr next_mod
    jmp write_mod
mods_done:
    jsr gear_name
    lda item_rank
    cmp #4
    bcs with_power
    lda tip_side
    bne with_power
    lda tip_rows
    cmp #2
    bcc +
    ldx #1
    jsr paint_row
+
    lda #1
    sta tip_rows
    jmp tip_numbers
with_power:
    lda #2
    sta tip_rows
    ldy #31
-
    lda #32
    sta tip_power,y
    lda #1
    sta tip_power+$9400,y
    dey
    bpl -
    ldx #0
    lda item_rank
    cmp #4
    bcs +
    jmp tip_numbers
+
    cmp #6
    bne +
    ldx item_type
+
    jsr power_offset
    ldy #0
-
    lda power_words,x
    sta tip_power,y
    inx
    iny
    cpy #22
    bcc -
    lda item_rank
    cmp #6
    bne ward_tip
    jsr unique_tip
    lda tip_side
    beq +
    ldx item_type
    ; End the description on a word boundary before the sale price.
    ; Keep the original full text outside town and on HUD badges.
    ldy shop_power_len-1,x
    lda #32
-
    sta tip_power,y
    iny
    cpy #19
    bcc -
+
    jmp tip_numbers
ward_tip:
    clc
    adc item_step
    asl
    asl
    asl
    jsr two_digits
    ldy tip_side
    beq +
    ; Leave thirteen columns for SELL 130 GOLD on powered items.
    stx tip_power+12
    sta tip_power+13
    ldx #10
-
    lda shop_ward,x
    sta tip_power,x
    dex
    bpl -
    lda #32
    sta tip_power+11
    sta tip_power+14
    lda #8
    sta tip_power+15
    lda #16
    sta tip_power+16
    jmp tip_numbers
+
    stx tip_power+20
    sta tip_power+21
    lda #8
    sta tip_power+23
    lda #16
    sta tip_power+24
    jmp tip_numbers
shop_power_len: !byte 11,13,12,11,17,13,18,15,14,14
shop_ward: !scr "ward 5s/10s"
simple_tip:
    jsr restore_tips
    lda tip_new
    sta tip
    ldy #39
    lda #32
-
    sta tip_name,y
    dey
    bpl -
    lda tip
    and #15
    tax
    lda tip
    cmp #144
    bcs status_text
    txa
    asl
    asl
    asl
    tax
    ldy #0
-
    cpy #6
    bcs +
    lda slot_word,y
    sta tip_name,y
+
    lda item_names,x
    sta tip_name+6,y
    inx
    iny
    cpy #8
    bcc -
    rts
slot_word: !scr "slot: "
status_text:
    jsr power_offset
    ldy #0
-
    lda power_words,x
    sta tip_name,y
    inx
    iny
    cpy #22
    bcc -
    lda tip
    cmp #144
    beq ++
    jmp unique_badge
++
    lda ward
    jsr two_digits
    stx tip_name+20
    sta tip_name+21
    lda #8
    sta tip_name+23
    lda #16
    sta tip_name+24
+
    rts
power_offset:
    lda power_index,x
    tax
    rts
power_index: !for i,0,10 { !byte i*22 }

; Each stat uses six cells, including the space before the next one.
stat_word:
    ora #48
    pha
    lda stat_idx,y
    tax
    ldy tip_col
!for i,0,2 {
    lda affix_stat+i,x
    sta tip_line+i,y
}
    lda #43
    sta tip_line+3,y
    pla
    sta tip_line+4,y
    tya
    clc
    adc #6
    sta tip_col
    rts
stat_idx: !byte 0,3,6,9,12,15,18,21
affix_stat: !scr "strintdexconfirmelbowdef"
; Rank determines the grammar. The first two bonus types select
; adjective and suffix. Highest tiers carry fixed, named equipment.
gear_name:
    ldy #0
    lda item_rank
    jsr name_part
    lda item_rank
    cmp #4
    bne +
    dey
    lda #25
    sta tip_name,y
    iny
    iny
+
    ldx item_type
    lda first_mod-1,x
    sta tip_stat
    lda item_rank
    beq type_word
    cmp #5
    bcs named
    cmp #3
    bcc +
    lda tip_stat
    clc
    adc #21
    jsr name_part
+
    lda tip_stat
    clc
    adc #17
    jsr name_part
type_word:
    lda item_type
    clc
    adc #6
    jsr name_part
    lda item_rank
    cmp #2
    bcc name_done
    cmp #5
    bcs name_done
    lda tip_stat
    clc
    adc #25
    jmp name_part
named:
    cmp #6
    bne named_myth
    lda item_type
    asl
    asl
    asl
    tax
-
    lda relic_names-8,x
    cmp #32
    beq +
    sta tip_name,y
    iny
    inx
    bne -
+
    iny
    jmp type_word
named_myth:
    lda #29
    jsr name_part
    jmp type_word
name_done:
    rts
; Each word has eight bytes. A slash in the source name table marks
; an internal space to distinguish "of ..." from the padding.
name_part:
    asl
    asl
    asl
    tax
    lda #8
    sta tip_col
-
    lda name_words,x
    cmp #32
    beq part_space
    cmp #47
    bne +
    lda #32
+
    sta tip_name,y
    inx
    iny
    dec tip_col
    bne -
part_space:
    iny
    rts
name_words:
    !scr "common  ","uncommon","epic    ","rare    ","legendar","mythic  ","unique  "
    !scr "sword   ","crossbow","ring    ","amulet  ","armor   ","shield  "
    !scr "helmet  ","leggings","belt    ","shoes   "
    !scr "mighty  ","wise    ","swift   ","stout   "
    !scr "deftly  ","boldly  ","hotly   ","wildly  "
    !scr "of/wit  ","of/aim  ","of/life ","of/fire "
    !scr "maji's  "
relic_names:
    !scr "nyx's   ","sol's   ","echo's  ","ora's   ","titan's "
    !scr "rime's  ","veda's  ","aeon's  ","iris's  ","gale's  "
tips_end:
