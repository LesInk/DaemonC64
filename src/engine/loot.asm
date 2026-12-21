; A floor item is its own record. Four bytes encode a tier (0..6),
; a type (1..10) and a zero-based item level (0..31). Every quadrant
; maps directly to a colored glyph, including during a camera pan.
;   TL $80 + tier*16 + type-pair (pair 4 uses $f0+tier instead)
;   TR base+4 + type parity*2 + level bit 4
;   BL base+8 + level bits 3..2, BR base+12 + level bits 1..0.
; Monsters restore the same four bytes through their normal underlays.
box_cells: !fill 4,0
box_base: !byte 0
box_pair: !byte 0
box_tile: !byte 0
box_local: !byte 0
box_pass: !byte 0
loot_check:
    cmp #128
    bcs pick_gear
    cmp #FIRE_TILE
    beq loot_return
    bcc +
    jmp use_portal
+
    cmp #28
    beq use_stair
    cmp #29
    bne loot_return
use_stair:
    inc on_stair
    ldx stair_lock
    bne loot_return
    ldx #1
    cmp #29
    beq stair_pending
    ldx #8
stair_pending:
    stx stair_cmd
loot_return:
    rts

pick_gear:
    sta box_tile
    lda collect_plane
    sec
    sbc #>A_SAVED
    pha
    and #1
    clc
    adc a_x
    sta gx
    pla
    lsr
    clc
    adc a_y
    sta gy
    lda box_tile
    jsr read_box
    beq loot_return
    jsr bag_add
    bcs loot_return
    inc box_pass
    jsr scan_box
    jmp box_dirty

; Share the decoder between hover and collection. If a monster
; covers any part, defer collection until all four cells can be read.
read_box:
    cmp #240
    bcs box_top
    pha
    and #4
    beq +
    dec gx
+
    pla
    and #8
    beq box_top
    dec gy
box_top:
    lda #0
    sta box_pass
    jsr scan_box
    bcc box_fail
    lda box_cells+1
    and #$70
    sta box_base
    lda box_cells
    cmp #240
    bcc +
    lda #4
+
    and #7
    asl
    sta box_pair
    lda box_cells+1
    and #2
    lsr
    ora box_pair
    clc
    adc #1
    ora box_base
    pha
    lda box_cells+1
    and #1
    asl
    asl
    sta box_pair
    lda box_cells+2
    and #3
    ora box_pair
    asl
    asl
    sta box_pair
    lda box_cells+3
    and #3
    ora box_pair
    sta gear_level
    pla
    rts
box_fail:
    lda #0
    rts

scan_box:
    ldx #3
box_cell:
    txa
    lsr
    clc
    adc gy
    sta g_tmp
    tay
    lda cache_lo,y
    sta dstptr
    lda cache_hi,y
    sta dstptr+1
    txa
    and #1
    clc
    adc gx
    tay
    sec
    sbc a_x
    cmp #2
    bcs box_world
    sta box_local
    lda g_tmp
    sec
    sbc a_y
    cmp #2
    bcs box_world
    asl
    adc box_local
    adc #>A_SAVED
    sta dstptr+1
    lda #0
    sta dstptr
    tay
box_world:
    lda box_pass
    bne box_erase
    lda (dstptr),y
    bpl box_hidden
    sta box_cells,x
    jmp box_next
box_erase:
    lda #0
    sta (dstptr),y
box_next:
    dex
    bpl box_cell
    sec
    rts
box_hidden:
    clc
    rts
on_stair: !byte 0
stair_lock: !byte 0

; Carry is set if all sixteen slots were occupied.
bag_add:
    ldx #0
-
    ldy bag,x
    beq +
    inx
    cpx #16
    bcc -
    rts
+
    sta bag,x
    lda gear_level
    sta bag_levels,x
    clc
    rts

; Generator, monster death and manual drops use the same encoder.
place_item:
    sta placed_tile
    jsr box_pointer
    lda placed_tile
    bmi encode_gear
    sta (dstptr),y
    rts
encode_gear:
    and #$f0
    sta box_base
    lda placed_tile
    and #15
    sec
    sbc #1
    lsr
    sta box_pair
    lda #0
    rol
    asl
    ora #4
    ora box_base
    ldx gear_level
    cpx #16
    bcc +
    ora #1
+
    iny
    sta (dstptr),y
    dey
    lda box_pair
    cmp #4
    bcc +
    lda box_base
    lsr
    lsr
    lsr
    lsr
    and #7
    ora #$f0
    bne ++
+
    ora box_base
++
    sta (dstptr),y
    tya
    ora #128
    tay
    txa
    lsr
    lsr
    and #3
    ora #8
    ora box_base
    sta (dstptr),y
    iny
    txa
    and #3
    ora #12
    ora box_base
    sta (dstptr),y
    rts
box_pointer:
    ldx gy
    ldy gx
    lda cache_lo,x
    sta dstptr
    lda cache_hi,x
    sta dstptr+1
    rts
; Only empty floor may host a new footprint. Edges outside the map
; must fail before accessing the world pointer table.
box_free:
    lda gx
    cmp #127
    bcs box_busy
    lda gy
    cmp #127
    bcs box_busy
    jsr box_pointer
    lda (dstptr),y
    iny
    ora (dstptr),y
    bne box_busy
    tya
    ora #128
    tay
    lda (dstptr),y
    dey
    ora (dstptr),y
    rts
box_busy:
    lda #1
    rts
box_dirty:
    lda gx
    sta a_left
    lda gy
    sta a_top
    lda #2
    sta a_width
    sta a_height
    lda #0
    sta red_bit
    jmp a_dirty_rect
loot_end:
