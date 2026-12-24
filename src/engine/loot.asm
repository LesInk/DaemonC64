; Both rows of a 2x2 item carry its type on the left and rarity on
; the right. The low bits store a zero-based level, 0..31.
; TL 128+4*type+level[1:0]   TR 208+2*rank+level[4]
; BL 168+4*type+level[3:2]   BR 224+2*rank+level[4]
; Type is zero-based here. The duplicated bit keeps both rows symmetric.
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
    cmp #32
    bcc +
    ; The other three quadrants are interleaved up/down pairs.
    and #1
    ora #28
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
    dec $01
    jsr forget_drop
    jsr remember_pickup
    inc $01
    inc box_pass
    jsr scan_box
    jmp box_dirty

; Share the decoder between hover and collection. If a monster
; covers any part, defer collection until all four cells can be read.
read_box:
    cmp #208
    bcc box_left
    dec gx
    cmp #224
    bcc box_top
    bcs box_lower
box_left:
    cmp #168
    bcc box_top
box_lower:
    dec gy
box_top:
    lda #0
    sta box_pass
    jsr scan_box
    bcc box_fail
    lda box_cells
    and #3
    sta box_pair
    lda box_cells+2
    and #3
    asl
    asl
    ora box_pair
    sta gear_level
    lda box_cells+1
    and #1
    beq +
    lda gear_level
    ora #16
    sta gear_level
+
    lda box_cells
    sec
    sbc #128
    lsr
    lsr
    clc
    adc #1
    sta box_pair
    lda box_cells+3
    and #14
    asl
    asl
    asl
    ora box_pair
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
    and #15
    tax
    dex
    txa
    asl
    asl
    ora #128
    sta box_base
    lda gear_level
    and #3
    ora box_base
    sta (dstptr),y
    iny
    lda placed_tile
    and #$70
    lsr
    lsr
    lsr
    ; Use bit zero for the high level bit, preserving the rank bits.
    ldx gear_level
    cpx #16
    adc #208
    sta (dstptr),y
    pha
    tya
    ora #128
    tay
    pla
    clc
    adc #16
    sta (dstptr),y
    dey
    lda gear_level
    lsr
    lsr
    and #3
    ora box_base
    clc
    adc #40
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
