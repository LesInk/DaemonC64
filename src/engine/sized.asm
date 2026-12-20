!if COMPOSITE {
    HASH_HEAD=$5800 : HASH_NEXT=$5900 : HASH_X=$5980 : HASH_Y=$5a00 : HASH_ITEM=$5a80
} else {
    HASH_HEAD=$7000 : HASH_NEXT=$7100 : HASH_X=$7180 : HASH_Y=$7200 : HASH_ITEM=$7280
}
; Experimental footprint actors and smooth X/Y camera. Bank 3 holds eight
; precomputed vertical-pair fonts; horizontal phase uses D016. D011 stays fixed.
grid_init:
!if COMPOSITE {
    jmp c_init
} else {
    ; The bank changes on the blank last header scanline. Give its alphabet
    ; dedicated codes whose last scanline is blank in EVERY playfield font.
    lda #$90
    sta dstptr
    lda #$4e
    sta dstptr+1
    lda #0
    sta s_header_i
s_copy_header_char:
    ldx s_header_i
    lda s_header_codes,x
    pha
    asl
    asl
    asl
    sta srcptr
    pla
    lsr
    lsr
    lsr
    lsr
    lsr
    clc
    adc #$48
    sta srcptr+1
    ldy #7
s_copy_header_pixels:
    lda (srcptr),y
    sta (dstptr),y
    dey
    bpl s_copy_header_pixels
    clc
    lda dstptr
    adc #8
    sta dstptr
    bcc +
    inc dstptr+1
+
    inc s_header_i
    lda s_header_i
    cmp #30
    bne s_copy_header_char
    ldx #79
s_remap_header:
    lda $4400,x
    tay
    lda s_header_map,y
    sta $4400,x
    dex
    bpl s_remap_header
    ; Rebuild RAM beneath I/O explicitly: PRG autoload is not a guarantee that
    ; bytes destined for $d000-$dfff reached the underlying character RAM.
    lda #$34
    sta $01
    lda #0
    sta s_init_phase
s_init_font:
    lda #0
    sta dstptr
    lda s_init_phase
    asl
    asl
    asl
    clc
    adc #$c4
    sta dstptr+1
    lda #0
    sta s_init_a
s_init_pair_a:
    lda #0
    sta s_init_b
s_init_pair_b:
    lda s_init_a
    asl
    asl
    asl
    tax
    ldy #0
s_init_upper:
    lda sized_art,x
    sta $7500,y
    inx
    iny
    cpy #8
    bne s_init_upper
    lda s_init_b
    asl
    asl
    asl
    tax
    ldy #0
s_init_lower:
    lda sized_art,x
    sta $7508,y
    inx
    iny
    cpy #8
    bne s_init_lower
    ldx s_init_phase
    ldy #0
s_init_pixels:
    lda $7500,x
    sta (dstptr),y
    inx
    iny
    cpy #8
    bne s_init_pixels
    clc
    lda dstptr
    adc #8
    sta dstptr
    bcc +
    inc dstptr+1
+
    inc s_init_b
    lda s_init_b
    cmp #9
    bne s_init_pair_b
    inc s_init_a
    lda s_init_a
    cmp #9
    bne s_init_pair_a
    lda #0
    ldy #7
s_init_blank:
    sta (dstptr),y
    dey
    bpl s_init_blank
    ; Codes 210..239: only row 7 is needed while the bank switches.
    ldy #15
s_init_header_blank:
    lda #0
    sta (dstptr),y
    tya
    clc
    adc #8
    tay
    cpy #255
    bne s_init_header_blank
    inc s_init_phase
    lda s_init_phase
    cmp #8
    beq +
    jmp s_init_font
+
    lda #$35
    sta $01
    rts
}

grid_reset:
!if COMPOSITE { jsr c_reset }
    lda #0
    ldx #0
s_reset_occ:
!for page,0,7 { sta $6800+page*256,x }
    inx
    bne s_reset_occ
    ; Restore the terrain pair cache without touching the font bank.
    lda #0
    sta g_ty
s_reset_row:
    lda #0
    sta g_tx
s_reset_cell:
    jsr s_terrain
!if COMPOSITE {
    asl
    sta s_code
    inc g_ty
    jsr s_terrain
    dec g_ty
    clc
    adc s_code
} else {
    sta s_code
    asl
    asl
    asl
    clc
    adc s_code
    sta s_code
    inc g_ty
    jsr s_terrain
    dec g_ty
    clc
    adc s_code
    adc #128
}
    ldy g_ty
    sta s_saved_kind
    jsr s_cache_pointer
    lda s_saved_kind
    ldy #0
    sta (map_a),y
    inc g_tx
    bpl s_reset_cell
    inc g_ty
    bpl s_reset_row
    ldx #ITEM_COUNT-1
s_reset_items:
!if COMPOSITE {
    txa
    sec
    sbc #1
    and #3
    sta g_tmp
    asl
    clc
    adc g_tmp
    adc #18
} else {
    txa
    and #7
    clc
    adc #18
}
    sta g_item_x,x
!if COMPOSITE {
    txa
    sec
    sbc #1
    lsr
    lsr
    sta g_tmp
    asl
    clc
    adc g_tmp
    adc #19
} else {
    txa
    lsr
    lsr
    lsr
    clc
    adc #20
}
    sta g_item_y,x
    txa
    and #3
    clc
    adc #1
    sta g_item_kind,x
!if COMPOSITE {
    tay
    lda c_item_colors_table,y
    sta g_item_color,x
}
    lda #1
    ldy g_item_kind,x
    cpy #1
    bne +
    lda #7
+
    sta g_item_qty,x
    dex
    bpl s_reset_items
    lda #14
    sta g_item_x
    lda #24
    sta g_item_y
    ldx #CREATURE_COUNT
s_reset_actors:
    lda s_start_x,x
    sta g_x,x
    lda s_start_y,x
    sta g_y,x
    txa
    and #7
    sta g_dir,x
    lda #0
    sta g_steps,x
    txa
    beq s_player_size
    sec
    sbc #1
s_size_mod:
    cmp #3
    bcc +
    sbc #3
    bcs s_size_mod
+
    clc
    adc #1
    bne s_store_size
s_player_size:
    lda #2
s_store_size:
    sta g_size,x
!if COMPOSITE {
    tay
    lda c_actor_colors_table,y
    cpx #0
    bne +
    lda #1
+
    sta g_actor_color,x
}
    stx s_actor
    jsr s_actor_rect
    lda #1
    sta s_clear
    jsr s_occupy
    ldx s_actor
    dex
    bpl s_reset_actors
    ; Paint ground before actors, using the pair cache as the combined world.
    ldx #ITEM_COUNT-1
s_initial_items:
    stx g_index
    lda g_item_kind,x
    jsr s_item_shape
    lda g_item_x,x
    sta s_base_x
    lda g_item_y,x
    sta s_base_y
    jsr s_paint
    ldx g_index
    dex
    bpl s_initial_items
    jsr s_ground_index
    ldx #CREATURE_COUNT
s_initial_actors:
    stx s_actor
    jsr s_actor_rect
    jsr s_actor_code
    jsr s_paint
    ldx s_actor
    dex
    bpl s_initial_actors
    ldx #EFFECT_COUNT-1
s_reset_fx:
    lda g_fx_start_x,x
    sta g_fx_x,x
    lda g_fx_start_y,x
    sta g_fx_y,x
    txa
    and #7
    sta g_fx_dir,x
    lda #0
    sta g_fx_ticks,x
    sta g_fx_age,x
    sta g_fx_seen_lo,x
    sta g_fx_seen_hi,x
    dex
    bpl s_reset_fx
    ldx #g_zero_end-g_zero_start-1
    lda #0
s_reset_counts:
    sta g_zero_start,x
    dex
    bpl s_reset_counts
    sta g_fx_cursor
    sta g_fx_maxgap
    sta g_probe_mask
    sta g_build_turn
    sta g_build_turn+1
    sta g_front_turn
    sta g_front_turn+1
    sta g_build_step
    sta g_build_step+1
    sta g_front_step
    sta g_front_step+1
    sta g_job_overrun
    sta s_phase_back
    sta s_phase_front
    sta front
    lda #8
    sta coarse_x
    sta g_front_cx
    sta s_old_cx
    lda #16
    sta coarse_y
    sta g_front_cy
    sta s_old_cy
    jsr s_render
    lda #1
    sta front
    jsr s_render
    lda #0
    sta front
    sta render_count
    sta render_count+1
!if COMPOSITE {
    lda c_front_back
    sta front
    lda c_bank_back
    sta c_bank_front
    jsr c_initial_colors
}
    rts

; Terrain returns 0 floor, 1 wall. Operates in 8px world cells.
s_terrain:
    lda g_tx
    lsr
    and #7
    bne s_wall_y
    lda g_ty
    lsr
    and #7
    cmp #4
    beq s_wall_y
    cmp #5
    bne s_wall_yes
s_wall_y:
    lda g_ty
    lsr
    and #7
    bne s_wall_no
    lda g_tx
    lsr
    and #7
    cmp #4
    beq s_wall_no
    cmp #5
    beq s_wall_no
s_wall_yes:
    lda #1
    rts
s_wall_no:
    lda #0
    rts

s_cache_pointer:
    ldy g_ty
    lda cache_lo,y
    clc
    adc g_tx
    sta map_a
    lda cache_hi,y
    sta map_a+1
    ldy #0
    rts

; Replace a world cell's base glyph and repair BOTH affected vertical pairs.
s_set_cell:
!if COMPOSITE {
    jmp c_set_cell
} else {
    jsr s_cache_pointer
    ldy #0
    lda (map_a),y
    tax
    lda s_lower,x
    clc
    adc s_times9
    adc #128
    sta (map_a),y
    dec g_ty
    jsr s_cache_pointer
    lda (map_a),y
    tax
    lda s_upper9,x
    clc
    adc s_code
    adc #128
    sta (map_a),y
    inc g_ty
    rts
}

s_actor_rect:
    lda g_x,x
    sta s_base_x
    lda g_y,x
    sta s_base_y
    lda g_size,x
    sta s_size
    rts
s_actor_code:
!if COMPOSITE {
    jsr c_capture_actor_ground
    lda #0
    cpx #0
    beq +
    lda g_size,x
+
    sta c_shape
    rts
}
    lda #2
    cpx #0
    beq +
    lda g_size,x
    clc
    adc #2
+
    sta s_code
    rts
s_item_shape:
!if COMPOSITE {
    clc
    adc #3
    sta c_shape
    tax
    ldy c_shape_sizes,x
    sty s_size
    ldx g_index
    rts
}
    ldy #1
    cmp #1
    beq s_gold
    cmp #3
    beq s_potion
    ldy #2
    lda #8
    bne s_item_shaped
s_gold:
    lda #6
    bne s_item_shaped
s_potion:
    lda #7
s_item_shaped:
    sty s_size
    sta s_code
    rts

s_paint:
!if COMPOSITE { jsr c_note_rect }
!if COMPOSITE { jmp c_paint_rect }
!if COMPOSITE { lda #COMPOSITE_PAIRS : sta c_temp_count }
!if COMPOSITE = 0 {
    lda s_code
    asl
    asl
    asl
    clc
    adc s_code
    sta s_times9
}
    lda #0
    sta s_row
s_paint_row:
    lda #0
    sta s_col
s_paint_cell:
    lda s_base_x
    clc
    adc s_col
    sta g_tx
    lda s_base_y
    clc
    adc s_row
    sta g_ty
!if COMPOSITE { jsr c_component }
    jsr s_set_cell
    inc s_col
    lda s_col
    cmp s_size
    bne s_paint_cell
    inc s_row
    lda s_row
    cmp s_size
    bne s_paint_row
!if COMPOSITE { lda #0 : sta c_capture }
    rts

; Rectangle iterator sets or clears occupancy. Actor index is saved separately.
s_rect_masks:
    lda s_size
    sec
    sbc #1
    asl
    asl
    asl
    sta g_tmp
    lda s_base_x
    and #7
    ora g_tmp
    tax
    lda s_masks_lo,x
    sta s_mask_lo
    lda s_masks_hi,x
    sta s_mask_hi
    lda s_base_x
    lsr
    lsr
    lsr
    sta s_occ_byte
    lda #0
    sta s_row
    rts
s_occ_row_ptr:
    lda s_base_y
    clc
    adc s_row
    tay
    lda g_occ_lo,y
    ora s_occ_byte
    sta map_b
    lda g_occ_hi,y
    sta map_b+1
    ldy #0
    rts
s_occupy:
    jsr s_rect_masks
s_occ_row:
    jsr s_occ_row_ptr
    lda s_clear
    beq s_clear_row
    lda (map_b),y
    ora s_mask_lo
    sta (map_b),y
    iny
    lda (map_b),y
    ora s_mask_hi
    jmp s_save_row
s_clear_row:
    lda s_mask_lo
    eor #255
    and (map_b),y
    sta (map_b),y
    iny
    lda s_mask_hi
    eor #255
    and (map_b),y
s_save_row:
    sta (map_b),y
    inc s_row
    lda s_row
    cmp s_size
    bne s_occ_row
    rts
s_rect_cell:
    lda s_base_x
    clc
    adc s_col
    sta g_tx
    lda s_base_y
    clc
    adc s_row
    sta g_ty
    rts
s_occ_pointer:
    lda g_tx
    lsr
    lsr
    lsr
    sta g_tmp
    ldy g_ty
    lda g_occ_lo,y
    ora g_tmp
    sta map_b
    lda g_occ_hi,y
    sta map_b+1
    lda g_tx
    and #7
    tay
    lda pixel_bits,y
    sta g_bit
    ldy #0
    rts

grid_move:
    lda step_count
    and #31
    cmp #1
    bne +
    inc g_turn
    bne +
    inc g_turn+1
+
    lda step_count
    and #7
    cmp #3
    bne +
    ldx #0
    beq s_actor_due
+
    ldx #CREATURE_COUNT
s_find_actor:
    lda step_count
    and #31
    cmp s_schedule,x
    beq s_actor_due
    dex
    bpl s_find_actor
    rts
s_actor_due:
!if COMPOSITE { lda #0 : sta c_moved : inc c_defer_colors }
    stx s_actor
    inc g_steps,x
    lda g_steps,x
    and #7
    bne +
    inc g_dir,x
    lda g_dir,x
    and #7
    sta g_dir,x
+
    lda scenario
    cmp #1
    beq s_fixture
    cmp #2
    bne s_regular
s_fixture:
    cpx #0
    bne s_walker
    lda scenario
    cmp #1
    bne +
    rts
+
    lda g_steps
    sec
    sbc #1
    and #7
    tay
    lda g_player_x,y
    sta s_new_x
    lda g_player_y,y
    sta s_new_y
    jmp s_move_start
s_walker:
    cpx #1
    bne s_regular
    lda g_turn
    sec
    sbc #1
    and #3
    tay
    lda g_walker_x,y
    sta s_new_x
    lda g_walker_y,y
    sta s_new_y
    jmp s_move_start
s_regular:
    ldy g_dir,x
    lda g_x,x
    clc
    adc g_dx,y
    sta s_new_x
    lda g_y,x
    clc
    adc g_dy,y
    sta s_new_y
s_move_start:
    jsr s_actor_rect
    lda #0
    sta s_clear
    jsr s_occupy
    lda s_new_x
    sta s_base_x
    lda s_new_y
    sta s_base_y
!if POINT_COLLISION { lda #1 : sta s_size }
    lda s_base_x
    cmp #2
    bcc s_block_far
    clc
    adc s_size
    cmp #127
    bcs s_block_far
    lda s_base_y
    cmp #2
    bcc s_block_far
    clc
    adc s_size
    cmp #127
    bcs s_block_far
    ; Width/height <=3 cells span at most two 16px terrain tiles per axis.
    lda s_base_x
    sta g_tx
    lda s_base_y
    sta g_ty
    jsr s_terrain
    bne s_block_far
    lda s_base_x
    clc
    adc s_size
    sec
    sbc #1
    sta g_tx
    jsr s_terrain
    bne s_block_far
    lda s_base_y
    clc
    adc s_size
    sec
    sbc #1
    sta g_ty
    jsr s_terrain
    bne s_block_far
    lda s_base_x
    sta g_tx
    jsr s_terrain
    bne s_block_far
    jsr s_rect_masks
s_check_occ_row:
    jsr s_occ_row_ptr
    lda (map_b),y
    and s_mask_lo
    bne s_block_far
    iny
    lda (map_b),y
    and s_mask_hi
    bne s_block_far
    inc s_row
    lda s_row
    cmp s_size
    bne s_check_occ_row
    jmp s_candidate_good
s_block_far:
    jmp s_blocked
s_candidate_good:
!if COMPOSITE { inc c_moved }
    ; Rebuild old cells from ground layers before painting the new footprint.
    ldx s_actor
    jsr s_actor_rect
    jsr s_restore
    ldx s_actor
    lda s_new_x
    sta g_x,x
    lda s_new_y
    sta g_y,x
!if COMPOSITE {
    stx g_tmp
    lda #(ITEM_COUNT+CREATURE_COUNT)
    sec
    sbc g_tmp
    jsr c_mark_color_record
    inc c_world_gen
}
    inc g_moves
    bne s_move_finish
    inc g_moves+1
    jmp s_move_finish
s_blocked:
    ldx s_actor
    lda g_dir,x
    clc
    adc #1
    and #7
    sta g_dir,x
    inc g_blocked
    bne s_move_finish
    inc g_blocked+1
s_move_finish:
!if COMPOSITE {
    ldx s_actor
    lda g_size,x
    cmp #3
    bne c_not_large_move
    inc c_defer_colors
c_not_large_move:
}
    ldx s_actor
    jsr s_actor_rect
    lda #1
    sta s_clear
    jsr s_occupy
!if COMPOSITE {
    ; A blocked move changed neither footprint nor artwork. Occupancy was
    ; temporarily removed for collision testing, so restore its bits, but
    ; do not repaint the same glyphs or expand every matrix's dirty bounds.
    lda c_moved
    beq c_actor_paint_done
}
    ldx s_actor
    jsr s_actor_code
    jsr s_paint
!if COMPOSITE { c_actor_paint_done: }
    ldx s_actor
    cpx #1
    bne +
    lda g_turn
    sta g_build_turn
    lda g_turn+1
    sta g_build_turn+1
+
    lda scenario
    cmp #2
    bne s_move_done
    cpx #0
    bne s_move_done
    jsr s_pickup
s_move_done:
    rts

; Restore only the vacated footprint; other actors cannot occupy these cells.
s_restore:
!if COMPOSITE {
    jsr c_note_rect
    lda #COMPOSITE_PAIRS
    sta c_temp_count
    lda #0
    sta c_capture
    ldx s_actor
    lda c_under_valid,x
    sta c_use_underlay
    txa
    asl
    asl
    asl
    sta g_tmp
    txa
    clc
    adc g_tmp
    sta c_under_index
    lda c_use_underlay
    beq +
    jmp c_restore_rect
+
}
    lda #0
    sta s_row
s_restore_row:
    lda #0
    sta s_col
s_restore_cell:
    jsr s_rect_cell
!if COMPOSITE {
    lda c_use_underlay
    beq c_ground_uncached
    ldx c_under_index
    lda c_underlay,x
    sta s_code
    inc c_under_index
    jmp s_ground_ready
c_ground_uncached:
}
    jsr s_terrain
    sta s_code
    lda g_ty
    asl
    asl
    asl
    eor g_tx
    tax
    lda HASH_HEAD,x
    tax
s_ground_search:
    cpx #255
    beq s_ground_ready
    lda HASH_X,x
    cmp g_tx
    bne s_ground_next
    lda HASH_Y,x
    cmp g_ty
    bne s_ground_next
    ldy HASH_ITEM,x
!if COMPOSITE {
    lda g_item_kind,y
    beq s_ground_next
    clc
    adc #3
    sta c_ground_shape
    lda g_ty
    sec
    sbc g_item_y,y
    sta c_ground_row
    lda g_tx
    sec
    sbc g_item_x,y
    sta c_ground_col
    jsr c_ground_component
    jmp s_ground_ready
} else {
    lda g_item_kind,y
    beq s_ground_next
    cmp #1
    beq s_ground_gold
    cmp #3
    beq s_ground_potion
    lda #8
    bne s_ground_code
s_ground_gold:
    lda #6
    bne s_ground_code
s_ground_potion:
    lda #7
s_ground_code:
    sta s_code
    jmp s_ground_ready
}
s_ground_next:
    lda HASH_NEXT,x
    tax
    jmp s_ground_search
s_ground_ready:
    lda s_code
    asl
    asl
    asl
    clc
    adc s_code
    sta s_times9
    jsr s_set_cell
    inc s_col
    lda s_col
    cmp s_size
    beq +
    jmp s_restore_cell
+
    inc s_row
    lda s_row
    cmp s_size
    beq +
    jmp s_restore_row
+
    rts

; Explicit fixture pickup, tested against intersecting item/player rectangles.
s_pickup:
    lda g_steps
    and #7
    cmp #4
    bne s_drop
    ldx #ITEM_COUNT-1
s_pick_item:
    lda g_item_kind,x
    beq s_pick_next
    lda g_item_x,x
    cmp g_x
    bcc s_pick_next
    sec
    sbc g_x
    cmp #2
    bcs s_pick_next
    lda g_item_y,x
    cmp g_y
    bcc s_pick_next
    sec
    sbc g_y
    cmp #2
    bcs s_pick_next
    ldy g_item_kind,x
    dey
    clc
    lda g_inventory_lo,y
    adc g_item_qty,x
    sta g_inventory_lo,y
    lda g_inventory_hi,y
    adc #0
    sta g_inventory_hi,y
!if COMPOSITE { lda g_item_kind,x : sta c_removed_kind }
    lda #0
    sta g_item_kind,x
!if COMPOSITE {
    stx g_index
    lda c_removed_kind
    jsr c_invalidate_ground
    ldx g_index
    inc c_world_gen
}
    inc g_pickups
    bne s_pick_next
    inc g_pickups+1
s_pick_next:
    dex
    bpl s_pick_item
    rts
s_drop:
    ; Reuse the slot only when the player has left its cell. This is a fixture.
    lda g_steps
    and #7
    bne s_pick_done
    lda g_item_kind
    bne s_pick_done
    lda #1
    sta g_item_kind
    lda #7
    sta g_item_qty
!if COMPOSITE {
    ldx #0
    lda #1
    jsr c_invalidate_ground
    inc c_world_gen
    lda #4
    sta c_shape
} else { lda #6 : sta s_code }
    lda #1
    sta s_size
    lda g_item_x
    sta s_base_x
    lda g_item_y
    sta s_base_y
    jsr s_paint
    inc g_drops
    bne s_pick_done
    inc g_drops+1
s_pick_done:
    rts

grid_loot_tick:
    lda g_item_kind
    beq s_loot_absent
    lda g_item_x
    sta g_tx
    lda g_item_y
    sta g_ty
    jsr s_occ_pointer
    lda (map_b),y
    and g_bit
    beq s_loot_exposed
    inc g_covered
    bne +
    inc g_covered+1
+
    lda #1
    sta g_was_covered
    rts
s_loot_exposed:
    inc g_exposed
    bne +
    inc g_exposed+1
+
    lda g_was_covered
    beq s_loot_absent
    inc g_recovered
    bne s_loot_absent
    inc g_recovered+1
s_loot_absent:
    lda #0
    sta g_was_covered
    rts

grid_publication:
!if COMPOSITE { jsr c_probe_publication }
    lda scenario
    cmp #1
    bne s_probe_done
    lda g_front_turn+1
    bne s_probe_done
    lda g_front_turn
    cmp #1
    beq s_probe_one
    cmp #2
    bne s_probe_done
    lda g_probe_mask
    and #2
    bne s_probe_done
    lda g_probe_mask
    ora #2
    sta g_probe_mask
    jmp grid_loot_probe_checkpoint
s_probe_one:
    lda g_probe_mask
    and #1
    bne s_probe_done
    inc g_probe_mask
grid_loot_probe_checkpoint:
    rts
s_probe_done:
    rts

; Camera phases advance every frame. Full matrices are copied on even frames
; and on a coarse boundary; actor work is on other, non-boundary frames.
grid_service:
!if FREEZE_SCROLL { lda #0 } else { lda glyph_phase }
    asl
    sta s_phase_back
!if COMPOSITE {
    lda glyph_phase
    cmp #2
    lda #0
    bcs +
    lda #2
+
    cmp c_bank_back
    bne s_need_matrix
}
    lda step_count
    and #1
    beq s_need_matrix
    lda coarse_x
    cmp s_old_cx
    bne s_need_matrix
    lda coarse_y
    cmp s_old_cy
!if COMPOSITE {
    bne s_need_matrix
    jsr c_prepare_colors
    ; A fine-only step can expose a new fringe without a matrix change.
    ; Reuse the displayed layout, keeping its original actor snapshot.
    jsr c_check_fringe
    lda c_need_color
    beq s_service_done
    lda #1
    sta ready
    jmp s_service_done
} else { beq s_service_done }
s_need_matrix:
    jsr s_render
!if COMPOSITE {
    lda c_color_back
    sta c_color_commit
    jsr c_check_color_commit
    lda #1
    sta c_live_color_ready
    lda c_matrix_hit
    bne +
    inc c_frame_builds
+
    jsr c_prepare_colors
}

!if COMPOSITE { jsr c_wait_live_patch }
    lda coarse_x
    sta s_old_cx
    sta g_build_cx
    lda coarse_y
    sta s_old_cy
    sta g_build_cy
    lda step_count
    sta g_build_step
    lda step_count+1
    sta g_build_step+1
    lda #1
    sta ready
s_service_done:
    inc render_count
    bne +
    inc render_count+1
+
    rts

s_render:
!if COMPOSITE {
    jmp c_render
} else {
    lda #0
    sta row_index
s_render_row:
    lda coarse_y
    clc
    adc row_index
    and #127
    tax
    lda cache_lo,x
    clc
    adc coarse_x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    lda row_index
    ldx front
    bne +
    clc
    adc #18
+
    tax
    lda s_copy_lo,x
    sta s_copy_call+1
    lda s_copy_hi,x
    sta s_copy_call+2
    ldy #0
s_copy_call:
    jsr s_copy_0
    inc row_index
    lda row_index
    cmp #18
    beq +
    jmp s_render_row
+
    rts

}

!source "src/engine/grid-effects.asm"
s_times9: !byte 0
!if COMPOSITE = 0 {
s_lower: !for code,0,255 { !byte ((code-128) % 9) & 255 }
s_upper9: !for code,0,255 { !byte (((code-128) / 9)*9) & 255 }

}

; Hash every occupied ground cell once. Removed records remain in chains but
; are ignored, so pickup/drop does not rebuild this index or erase other loot.
s_ground_index:
    ldx #0
    lda #255
s_hash_clear:
    sta HASH_HEAD,x
    inx
    bne s_hash_clear
    stx s_entry
    ldx #ITEM_COUNT-1
s_hash_record:
    stx g_index
    lda g_item_kind,x
    jsr s_item_shape
    lda g_item_x,x
    sta s_base_x
    lda g_item_y,x
    sta s_base_y
    lda #0
    sta s_row
s_hash_row:
    lda #0
    sta s_col
s_hash_cell:
    jsr s_rect_cell
    ldx s_entry
    lda g_tx
    sta HASH_X,x
    lda g_ty
    sta HASH_Y,x
    lda g_index
    sta HASH_ITEM,x
    lda g_ty
    asl
    asl
    asl
    eor g_tx
    tay
    lda HASH_HEAD,y
    sta HASH_NEXT,x
    txa
    sta HASH_HEAD,y
    inc s_entry
    inc s_col
    lda s_col
    cmp s_size
    bne s_hash_cell
    inc s_row
    lda s_row
    cmp s_size
    bne s_hash_row
    ldx g_index
    dex
    bpl s_hash_record
    rts
s_entry: !byte 0

s_mask_lo: !byte 0
s_mask_hi: !byte 0
s_occ_byte: !byte 0
s_masks_lo: !for size,1,3 { !for bit,0,7 { !byte (((1 << size)-1) << (16-size-bit)) >> 8 } }
s_masks_hi: !for size,1,3 { !for bit,0,7 { !byte (((1 << size)-1) << (16-size-bit)) & 255 } }

s_init_phase: !byte 0
s_init_a: !byte 0
s_init_b: !byte 0

!if COMPOSITE = 0 {
s_copy_lo: !byte <s_copy_0,<s_copy_1,<s_copy_2,<s_copy_3,<s_copy_4,<s_copy_5,<s_copy_6,<s_copy_7,<s_copy_8,<s_copy_9,<s_copy_10,<s_copy_11,<s_copy_12,<s_copy_13,<s_copy_14,<s_copy_15,<s_copy_16,<s_copy_17,<s_copy_18,<s_copy_19,<s_copy_20,<s_copy_21,<s_copy_22,<s_copy_23,<s_copy_24,<s_copy_25,<s_copy_26,<s_copy_27,<s_copy_28,<s_copy_29,<s_copy_30,<s_copy_31,<s_copy_32,<s_copy_33,<s_copy_34,<s_copy_35
s_copy_hi: !byte >s_copy_0,>s_copy_1,>s_copy_2,>s_copy_3,>s_copy_4,>s_copy_5,>s_copy_6,>s_copy_7,>s_copy_8,>s_copy_9,>s_copy_10,>s_copy_11,>s_copy_12,>s_copy_13,>s_copy_14,>s_copy_15,>s_copy_16,>s_copy_17,>s_copy_18,>s_copy_19,>s_copy_20,>s_copy_21,>s_copy_22,>s_copy_23,>s_copy_24,>s_copy_25,>s_copy_26,>s_copy_27,>s_copy_28,>s_copy_29,>s_copy_30,>s_copy_31,>s_copy_32,>s_copy_33,>s_copy_34,>s_copy_35

}
s_vic_back: !byte 0

!if COMPOSITE = 0 {
s_header_i: !byte 0
s_header_codes: !binary "build/stress/assets/header-codes.bin"
s_header_map: !binary "build/stress/assets/header-map.bin"
s_sprite_ptrs: !byte 30,31,63,95,127,159,191,223

}
!if COMPOSITE { !source "src/engine/composite.asm" }
