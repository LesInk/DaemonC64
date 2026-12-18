grid_init:
    ldx #63
g_copy_art:
    lda grid_art,x
    sta $4c80,x
    sta $5c80,x
    dex
    bpl g_copy_art
    lda #0
    sta front
    sta glyph_phase
    jsr render_glyphs
    lda #1
    sta front
    jsr render_glyphs
    lda #0
    sta front
    rts

grid_reset:
    lda #0
    ldx #0
g_clear_occ:
!for page,0,7 { sta $6800+page*256,x }
    inx
    bne g_clear_occ
    ldx #CREATURE_COUNT
g_reset_actor:
    txa
    sec
    sbc #2
    and #7
    clc
    adc #20
    sta g_x,x
    txa
    sec
    sbc #2
    lsr
    lsr
    lsr
    clc
    adc #26
    sta g_y,x
    cpx #2
    bcs +
    lda #12
    sta g_x,x
    lda #22
    sta g_y,x
    cpx #0
    beq +
    inc g_x,x
    lda #24
    sta g_y,x
+
    txa
    and #7
    sta g_dir,x
    lda #0
    sta g_steps,x
    lda g_x,x
    sta g_tx
    lda g_y,x
    sta g_ty
    jsr g_occ_pointer
    lda (map_b),y
    ora g_bit
    sta (map_b),y
    dex
    bpl g_reset_actor
    ldx #ITEM_COUNT-1
g_reset_item:
    txa
    sec
    sbc #1
    and #7
    clc
    adc #18
    sta g_item_x,x
    txa
    sec
    sbc #1
    lsr
    lsr
    lsr
    clc
    adc #20
    sta g_item_y,x
    txa
    and #3
    clc
    adc #1
    sta g_item_kind,x
    lda #1
    ldy g_item_kind,x
    cpy #1
    bne +
    lda #7
+
    sta g_item_qty,x
    dex
    bpl g_reset_item
    lda #14
    sta g_item_x
    lda #24
    sta g_item_y
    ldx #EFFECT_COUNT-1
g_reset_fx:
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
    bpl g_reset_fx
    ldx #g_zero_end-g_zero_start-1
    lda #0
g_reset_counters:
    sta g_zero_start,x
    dex
    bpl g_reset_counters
    sta g_fx_cursor
    sta g_fx_maxgap
    sta grid_fx_msb
    sta g_front_turn
    sta g_front_turn+1
    sta g_build_turn
    sta g_build_turn+1
    sta g_job_overrun
    sta g_probe_mask
    lda #8
    sta coarse_x
    sta g_front_cx
    sta g_build_cx
    lda #16
    sta coarse_y
    sta g_front_cy
    sta g_build_cy
    lda #0
    sta front
    jsr render_view
    jsr grid_board
    lda #1
    sta front
    jsr render_view
    jsr grid_board
    lda #0
    sta front
    sta render_count
    sta render_count+1
    lda #255
    sta g_job
    rts

; Two deterministic publication checkpoints prove that the same treasure
; survives being covered, then appears again after the creature leaves.
grid_publication:
    lda scenario
    cmp #1
    bne g_probe_done
    lda g_front_turn+1
    bne g_probe_done
    lda g_front_turn
    cmp #1
    beq g_probe_covered
    cmp #2
    bne g_probe_done
    lda g_probe_mask
    and #2
    bne g_probe_done
    lda g_probe_mask
    ora #2
    sta g_probe_mask
    jmp grid_loot_probe_checkpoint
g_probe_covered:
    lda g_probe_mask
    and #1
    bne g_probe_done
    lda g_probe_mask
    ora #1
    sta g_probe_mask
grid_loot_probe_checkpoint:
    rts
g_probe_done:
    rts

; Candidate cell -> bit pointer, preserving actor index X.
g_occ_pointer:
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
    and #(STEP_PERIOD-1)
    beq +
    rts
+
    inc g_turn
    bne +
    inc g_turn+1
+
    ldx #0
g_actor_turn:
    inc g_steps,x
    lda g_turn
    and #7
    bne +
    lda g_dir,x
    clc
    adc #1
    and #7
    sta g_dir,x
+
    lda scenario
    cmp #1
    beq g_script_actor
    cmp #2
    beq g_script_actor
    jmp g_normal_actor
g_script_actor:
    cpx #0
    bne g_script_walker
    lda scenario
    cmp #1
    bne +
    jmp g_next_actor
+
    lda g_turn
    sec
    sbc #1
    and #7
    tay
    lda g_player_x,y
    sta g_tx
    lda g_player_y,y
    sta g_ty
    jmp g_try_move
g_script_walker:
    cpx #1
    bne g_normal_actor
    lda g_turn
    sec
    sbc #1
    and #3
    tay
    lda g_walker_x,y
    sta g_tx
    lda g_walker_y,y
    sta g_ty
    jmp g_try_move
g_normal_actor:
    ldy g_dir,x
    lda g_x,x
    clc
    adc g_dx,y
    sta g_tx
    lda g_y,x
    clc
    adc g_dy,y
    sta g_ty
g_try_move:
    jsr g_attempt
g_next_actor:
    inx
    cpx #CREATURE_COUNT+1
    beq g_actors_finished
    jmp g_actor_turn
g_actors_finished:
    lda scenario
    cmp #2
    bne g_no_pickup
    lda g_turn
    and #7
    cmp #4
    bne g_drop_test
    jsr g_pickup
g_drop_test:
    lda g_turn
    and #7
    bne g_no_pickup
    lda g_item_kind
    bne g_no_pickup
    lda g_turn
    lsr
    lsr
    lsr
    and #3
    clc
    adc #1
    sta g_item_kind
    cmp #1
    bne +
    lda #7
    bne g_drop_qty
+
    lda #1
g_drop_qty:
    sta g_item_qty
    inc g_drops
    bne g_no_pickup
    inc g_drops+1
g_no_pickup:
    rts

g_attempt:
    lda g_tx
    cmp #2
    bcc g_early_blocked
    cmp #126
    bcs g_early_blocked
    lda g_ty
    cmp #2
    bcc g_early_blocked
    cmp #126
    bcc g_attempt_bounds_ok
g_early_blocked:
    jmp g_move_blocked
g_attempt_bounds_ok:
    cpx #2
    bcc g_check_terrain
    lda scenario
    cmp #1
    beq g_fixture_bounds
    cmp #2
    beq g_fixture_bounds
    cmp #5
    bne g_check_terrain
g_fixture_bounds:
    lda g_tx
    cmp #20
    bcc g_move_blocked
    cmp #31
    bcs g_move_blocked
    lda g_ty
    cmp #26
    bcc g_move_blocked
    cmp #31
    bcs g_move_blocked
g_check_terrain:
    ldy g_ty
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    ldy g_tx
    lda (srcptr),y
    and #2
    bne g_move_blocked
    jsr g_occ_pointer
    lda (map_b),y
    and g_bit
    bne g_move_blocked
    lda g_tx
    sta g_wantx
    lda g_ty
    sta g_wanty
    lda g_x,x
    sta g_tx
    lda g_y,x
    sta g_ty
    jsr g_occ_pointer
    lda g_bit
    eor #255
    and (map_b),y
    sta (map_b),y
    lda g_wantx
    sta g_tx
    sta g_x,x
    lda g_wanty
    sta g_ty
    sta g_y,x
    jsr g_occ_pointer
    lda (map_b),y
    ora g_bit
    sta (map_b),y
    inc g_moves
    bne +
    inc g_moves+1
+
    rts
g_move_blocked:
    lda g_dir,x
    clc
    adc #1
    and #7
    sta g_dir,x
    inc g_blocked
    bne +
    inc g_blocked+1
+
    rts

g_pickup:
    ldx #ITEM_COUNT-1
g_pickup_item:
    lda g_item_kind,x
    beq g_pickup_next
    lda g_item_x,x
    cmp g_x
    bne g_pickup_next
    lda g_item_y,x
    cmp g_y
    bne g_pickup_next
    ldy g_item_kind,x
    dey
    clc
    lda g_inventory_lo,y
    adc g_item_qty,x
    sta g_inventory_lo,y
    lda g_inventory_hi,y
    adc #0
    sta g_inventory_hi,y
    lda #0
    sta g_item_kind,x
    inc g_pickups
    bne g_pickup_next
    inc g_pickups+1
g_pickup_next:
    dex
    bpl g_pickup_item
    rts

grid_effects:
    ldx #EFFECT_COUNT-1
g_effect_update:
    inc g_fx_ticks,x
    inc g_fx_age,x
    lda step_count
    and #31
    bne +
    lda g_fx_dir,x
    clc
    adc #1
    and #7
    sta g_fx_dir,x
+
    ldy g_fx_dir,x
    lda g_fx_x,x
    clc
    adc g_efdx,y
    sta g_fx_nx
    lda g_fx_y,x
    clc
    adc g_efdy,y
    sta g_fx_ny
    cmp #24
    bcc g_effect_bounce
    cmp #121
    bcs g_effect_bounce
    lda g_fx_nx
    cmp #8
    bcc g_effect_bounce
    cmp #233
    bcs g_effect_bounce
    sta g_fx_x,x
    lda g_fx_ny
    sta g_fx_y,x
    jmp g_effect_band
g_effect_bounce:
    lda g_fx_dir,x
    clc
    adc #4
    and #7
    sta g_fx_dir,x
g_effect_band:
    lda scenario
    cmp #4
    beq +
    cmp #7
    bne g_effect_next
+
    lda #72
    sta g_fx_y,x
g_effect_next:
    dex
    bpl g_effect_update
    lda #0
    sta grid_fx_msb
    sta g_loop
    lda g_fx_cursor
    sta g_index
g_schedule:
    ldx g_index
    lda g_fx_age,x
    cmp g_fx_maxgap
    bcc +
    sta g_fx_maxgap
+
    lda #0
    sta g_fx_age,x
    inc g_fx_seen_lo,x
    bne +
    inc g_fx_seen_hi,x
+
    ldy g_loop
    txa
    sta g_fx_ids,y
    lda g_fx_dir,x
    clc
    adc #64
    sta grid_fx_pointer,y
    lda g_fx_x,x
    clc
    adc #56
    sta actor_x,y
    bcc +
    lda grid_fx_msb
    ora bit_masks,y
    sta grid_fx_msb
+
    lda g_fx_y,x
    clc
    adc #67
    sta actor_y,y
    inc g_index
    lda g_index
    cmp #EFFECT_COUNT
    bcc +
    lda #0
    sta g_index
+
    inc g_loop
    lda g_loop
!if EFFECT_COUNT < 8 { cmp #EFFECT_COUNT } else { cmp #8 }
    bne g_schedule
!if STARVE_FX = 0 {
    lda g_index
    sta g_fx_cursor
}
    rts

; The painter uses world coordinates, terrain -> ground -> actors.
g_cell_pointer:
    lda g_tx
    sec
    sbc coarse_x
    cmp #32
    bcs g_offscreen
    sta g_localx
    lda g_ty
    sec
    sbc coarse_y
    cmp #18
    bcs g_offscreen
    tay
    lda screen_lo,y
    clc
    adc g_localx
    sta map_a
    lda screen_hi,y
    adc #0
    sta map_a+1
    lda front
    bne +
    lda map_a+1
    clc
    adc #16
    sta map_a+1
+
    clc
    ldy #0
    rts
g_offscreen:
    sec
    rts

grid_board:
    lda #ITEM_COUNT-1
    sta g_build_index
g_paint_all_items:
    jsr g_item_batch
    lda g_build_index
    cmp #255
    bne g_paint_all_items
    lda #CREATURE_COUNT
    sta g_build_index
g_paint_all_actors:
    jsr g_actor_batch
    lda g_build_index
    cmp #255
    bne g_paint_all_actors
    rts

g_item_batch:
!if ERASE_LOOT {
    lda g_x+1
    cmp g_item_x
    bne +
    lda g_y+1
    cmp g_item_y
    bne +
    lda #0
    sta g_item_kind
+
}
    lda #16
    sta g_batch
    ldx g_build_index
g_draw_item:
    lda g_item_kind,x
    beq g_item_next
    clc
    adc #147
    sta g_glyph
    lda g_item_x,x
    sta g_tx
    lda g_item_y,x
    sta g_ty
    jsr g_cell_pointer
    bcs g_item_next
    lda g_glyph
    sta (map_a),y
g_item_next:
    dex
    bmi g_batch_done
    dec g_batch
    bne g_draw_item
g_batch_done:
    stx g_build_index
    rts
g_actor_batch:
    lda #16
    sta g_batch
    ldx g_build_index
g_draw_actor:
    lda g_x,x
    sta g_tx
    lda g_y,x
    sta g_ty
    jsr g_cell_pointer
    bcs g_actor_next
    txa
    and #1
    clc
    adc #145
    cpx #0
    bne +
    lda #144
+
    sta (map_a),y
g_actor_next:
    dex
    bmi g_batch_done
    dec g_batch
    bne g_draw_actor
    jmp g_batch_done

grid_loot_tick:
    lda g_item_kind
    beq g_loot_absent
    lda g_item_x
    sta g_tx
    lda g_item_y
    sta g_ty
    jsr g_occ_pointer
    lda (map_b),y
    and g_bit
    beq g_loot_free
    inc g_covered
    bne +
    inc g_covered+1
+
    lda #1
    sta g_was_covered
    rts
g_loot_free:
    inc g_exposed
    bne +
    inc g_exposed+1
+
    lda g_was_covered
    beq g_loot_absent
    inc g_recovered
    bne g_loot_absent
    inc g_recovered+1
g_loot_absent:
    lda #0
    sta g_was_covered
    rts

; One bounded board-building job per video frame. World state changes
; once per STEP_PERIOD; the completed board is revealed atomically.
grid_service:
    lda step_count
    and #(STEP_PERIOD-1)
    bne g_service_job
    lda g_job
    cmp #255
    beq +
    inc g_job_overrun
+
    lda #0
    sta g_job
    lda coarse_x
    sta g_build_cx
    lda coarse_y
    sta g_build_cy
    lda g_turn
    sta g_build_turn
    lda g_turn+1
    sta g_build_turn+1
g_service_job:
    lda g_job
    cmp #255
    bne +
    jmp g_service_done
+
    lda coarse_x
    sta g_saved_cx
    lda coarse_y
    sta g_saved_cy
    lda g_build_cx
    sta coarse_x
    lda g_build_cy
    sta coarse_y
    lda g_job
    cmp #3
    bcs g_service_layers
    asl
    sta row_index
    asl
    clc
    adc row_index
    sta row_index
    clc
    adc #6
    sta g_row_end
    jsr g_copy_rows
    inc g_job
    lda g_job
    cmp #3
    bne g_service_restore
    lda #ITEM_COUNT-1
    sta g_build_index
    jmp g_service_restore
g_service_layers:
    cmp #3
    bne g_service_actors
    jsr g_item_batch
    lda g_build_index
    cmp #255
    bne g_service_restore
    lda #4
    sta g_job
    lda #CREATURE_COUNT
    sta g_build_index
    jmp g_service_restore
g_service_actors:
    jsr g_actor_batch
    lda g_build_index
    cmp #255
    bne g_service_restore
    lda #255
    sta g_job
    lda #1
    sta ready
g_service_restore:
    lda g_saved_cx
    sta coarse_x
    lda g_saved_cy
    sta coarse_y
g_service_done:
    inc render_count
    bne +
    inc render_count+1
+
    rts

g_copy_rows:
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
    ldx row_index
    lda screen_lo,x
    sta dstptr
    lda front
    eor #1
    asl
    asl
    asl
    asl
    clc
    adc screen_hi,x
    sta dstptr+1
    ldy #0
!for col,0,31 {
    lda (srcptr),y
    sta (dstptr),y
    iny
}
    inc row_index
    lda row_index
    cmp g_row_end
    beq +
    jmp g_copy_rows
+
    rts
