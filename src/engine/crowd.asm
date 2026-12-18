; One player + eight creatures + sixteen independently positioned shots.
; Hardware slots hold player/creatures 1..7; creature 8 uses four custom
; glyphs. Shots use a separate pool of sixteen composited dot glyphs.
crowd_reset:
    ldx #8
cr_body_reset:
    lda crowd_start_x,x
    sta crowd_x,x
    lda crowd_start_y,x
    sta crowd_y,x
    lda crowd_start_dx,x
    sta crowd_vx,x
    lda crowd_start_dy,x
    sta crowd_vy,x
    lda #0
    sta crowd_ticks,x
    sta crowd_moved,x
    dex
    bpl cr_body_reset
    ldx #15
cr_shot_reset:
    lda shot_start_x,x
    sta shot_x,x
    lda shot_start_y,x
    sta shot_y,x
    txa
    sta shot_dir,x
    lda #0
    sta shot_ticks,x
    sta shot_reason,x
    lda #128
    sta crowd_clear_a,x
    sta crowd_clear_b,x
    dex
    bpl cr_shot_reset
    lda #0
    sta crowd_peak_drawn
    sta crowd_peak_glyphs
    sta crowd_merges
    sta crowd_merges+1
    sta crowd_respawns
    sta crowd_respawns+1
    sta crowd_overflow
    sta crowd_restore_count
    sta crowd_restore_count+1
    lda #255
    sta crowd_cache_x
    sta crowd_cache_x+1
    sta crowd_cache_y
    sta crowd_cache_y+1
    lda #0
    ldx #127
cr_clear_pool:
    sta $4c80,x
    sta $5c80,x
    dex
    bpl cr_clear_pool
    rts

; Carry set requests a complete copy. Otherwise restore only the previous
; software layer in the back buffer, leaving cached terrain untouched.
crowd_restore:
    lda front
    eor #1
    tax
    lda coarse_x
    cmp crowd_cache_x,x
    bne cr_uncached
    lda coarse_y
    cmp crowd_cache_y,x
    bne cr_uncached
    lda crowd_restore_count,x
    beq cr_restore_done
    tay
    txa
    beq +
    tya
    clc
    adc #20
    tay
+
    dey
cr_restore_cell:
    lda crowd_restore_lo,y
    sta map_a
    lda crowd_restore_hi,y
    sta map_a+1
    lda crowd_restore_code,y
    sty cp_value
    ldy #0
    sta (map_a),y
    ldy cp_value
    dey
    lda front
    bne cr_restore_a_test
    cpy #19
    bne cr_restore_cell
    jmp cr_restore_done
cr_restore_a_test:
    cpy #255
    bne cr_restore_cell
cr_restore_done:
    lda #0
    sta crowd_restore_count,x
    clc
    rts
cr_uncached:
    lda coarse_x
    sta crowd_cache_x,x
    lda coarse_y
    sta crowd_cache_y,x
    lda #0
    sta crowd_restore_count,x
    sec
    rts

; Remember a terrain cell once, before replacing it with an overlay glyph.
; Input A is its original character; the particle index X is preserved.
cr_save_cell:
    sta cp_glyph
    stx cp_record_x
    lda front
    eor #1
    tax
    lda crowd_restore_count,x
    inc crowd_restore_count,x
    cpx #0
    beq +
    clc
    adc #20
+
    tax
    lda map_a
    sta crowd_restore_lo,x
    lda map_a+1
    sta crowd_restore_hi,x
    lda cp_glyph
    sta crowd_restore_code,x
    ldx cp_record_x
    lda cp_glyph
    rts

crowd_move:
    lda #0
    sta crowd_hw_msb
    ldx #8
cr_body:
    inc crowd_ticks,x
    ; Homing decisions are staggered; coordinates still update every frame.
    lda scenario
    cmp #2
    beq cr_home_test
    cmp #6
    bne cr_reverse_test
cr_home_test:
    cpx #0
    beq cr_reverse_test
    lda step_count
    and #7
    bne cr_reverse_test
    lda #1
    ldy crowd_x,x
    cpy crowd_x
    bcc +
    lda #255
+
    sta crowd_vx,x
    lda #1
    ldy crowd_y,x
    cpy crowd_y
    bcc +
    lda #255
+
    sta crowd_vy,x
cr_reverse_test:
    lda scenario
    cmp #5
    bne cr_motion
    lda step_count
    and #31
    bne cr_motion
    lda crowd_vx,x
    eor #255
    clc
    adc #1
    sta crowd_vx,x
    lda crowd_vy,x
    eor #255
    clc
    adc #1
    sta crowd_vy,x
cr_motion:
    lda crowd_x,x
    clc
    adc crowd_vx,x
    cmp #8
    bcc cr_turn_x
    cmp #233
    bcs cr_turn_x
    sta crowd_x,x
    inc crowd_moved,x
    jmp cr_y
cr_turn_x:
    lda crowd_vx,x
    eor #255
    clc
    adc #1
    sta crowd_vx,x
cr_y:
    lda crowd_y,x
    clc
    adc crowd_vy,x
    cmp #24
    bcc cr_turn_y
    cmp #113
    bcs cr_turn_y
    sta crowd_y,x
    jmp cr_band
cr_turn_y:
    lda crowd_vy,x
    eor #255
    clc
    adc #1
    sta crowd_vy,x
cr_band:
    lda scenario
    cmp #1
    beq cr_same_y
    cmp #6
    bcs cr_same_y
    jmp cr_hardware
cr_same_y:
    lda #64
    sta crowd_y,x
cr_hardware:
    cpx #8
    beq cr_next_body
    lda crowd_x,x
    clc
    adc #56
    sta actor_x,x
    bcc +
    lda crowd_hw_msb
    ora bit_masks,x
    sta crowd_hw_msb
+
    lda crowd_y,x
    clc
    adc #67
    sta actor_y,x
cr_next_body:
    dex
    bmi +
    jmp cr_body
+
    rts

; Screen pointer for unscrolled local pixel cp_x/cp_y. X is preserved.
cr_cell_pointer:
    lda cp_x
    lsr
    lsr
    lsr
    sta cp_col
    ldy cp_y
    lda cp_pixelrow_lo,y
    clc
    adc cp_col
    sta map_a
    lda cp_pixelrow_hi,y
    adc cp_backadd
    sta map_a+1
    rts

crowd_overlay:
    lda #0
    sta cp_backadd
    lda #$4c
    ldx front
    bne +
    lda #16
    sta cp_backadd
    lda #$5c
+
    sta cp_font
    sta srcptr+1
    sta dstptr+1
    lda crowd_x+8
    sec
    sbc fine_back
    sta cp_soft_x
    and #7
    sta cp_value
    lda crowd_y+8
    and #7
    asl
    asl
    asl
    ora cp_value
    tax
    lda crowd_mask_lo,x
    sta map_b
    lda crowd_mask_hi,x
    sta map_b+1
    lda #0
    sta cp_cell
cr_soft_cell:
    lda cp_cell
    and #1
    asl
    asl
    asl
    clc
    adc cp_soft_x
    sta cp_x
    lda cp_cell
    and #2
    asl
    asl
    clc
    adc crowd_y+8
    sta cp_y
    jsr cr_cell_pointer
    ldy #0
    lda (map_a),y
    jsr cr_save_cell
    ldy #0
    asl
    asl
    asl
    sta srcptr
    lda cp_cell
    clc
    adc #132
    sta (map_a),y
    asl
    asl
    asl
    sta dstptr
    ldy #0
!for i,0,7 {
    lda (srcptr),y
    ora (map_b),y
    sta (dstptr),y
    iny
}
    clc
    lda map_b
    adc #8
    sta map_b
    bcc +
    inc map_b+1
+
    inc cp_cell
    lda cp_cell
    cmp #4
    beq cr_particles
    jmp cr_soft_cell
cr_particles:
!if CROWD_PROFILE { +cp_stamp 12 }
    lda #0
    sta dstptr
    sta cp_count
    sta cp_hits
    sta cp_spawns
    sta cp_burst
    sta cp_storm
    lda step_count
    lsr
    lsr
    lsr
    lsr
    sta cp_heading
    lda scenario
    cmp #4
    bne +
    lda step_count
    and #31
    bne +
    inc cp_burst
+
    lda scenario
    cmp #7
    bne +
    lda step_count
    and #15
    bne +
    inc cp_storm
+
    lda #144
    sta cp_next
    lda front
    beq cr_clear_b
    ldx #15
cr_clear_old_a:
    ldy crowd_clear_a,x
    lda #0
    sta $4c00,y
    dex
    bpl cr_clear_old_a
    jmp cr_start_shots
cr_clear_b:
    ldx #15
cr_clear_old_b:
    ldy crowd_clear_b,x
    lda #0
    sta $5c00,y
    dex
    bpl cr_clear_old_b
cr_start_shots:
    ldx #15
cr_shot:
!if FREEZE_SHOT {
    cpx #3
    bne +
    jmp cr_next_shot
+
}
    inc shot_ticks,x
    lda #0
    sta shot_reason,x
    ; Radial bursts share an origin but each shot retains its own vector.
    lda cp_burst
    beq cr_hit_storm
    lda crowd_x
    clc
    adc #24
    sta shot_x,x
    lda crowd_y
    sta shot_y,x
    txa
    sta shot_dir,x
cr_hit_storm:
    lda cp_storm
    beq cr_shot_motion
    lda crowd_y
    clc
    adc #8
    sta shot_y,x
    txa
    and #1
    bne cr_from_right
    lda crowd_x
    sec
    sbc #14
    sta shot_x,x
    lda #0
    sta shot_dir,x
    jmp cr_shot_motion
cr_from_right:
    lda crowd_x
    clc
    adc #14
    sta shot_x,x
    lda #8
    sta shot_dir,x
cr_shot_motion:
    ldy shot_dir,x
    lda shot_x,x
    clc
    adc shot_dx,y
    sta shot_x,x
    sta shot_input_x,x
    lda shot_y,x
    clc
    adc shot_dy,y
    sta shot_y,x
    sta shot_input_y,x
    cmp #16
    bcc cr_bounds_hit
    cmp #128
    bcs cr_bounds_hit
    lda shot_x,x
    cmp #8
    bcc cr_bounds_hit
    cmp #240
    bcs cr_bounds_hit
    sec
    sbc crowd_x
    cmp #16
    bcs cr_draw_point
    lda shot_y,x
    sec
    sbc crowd_y
    cmp #16
    bcs cr_draw_point
    lda #2
    jmp cr_contact
cr_bounds_hit:
    lda #3
    jmp cr_contact
cr_draw_point:
    lda shot_x,x
    sec
    sbc fine_back
    sta cp_x
    and #7
    tay
    lda pixel_bits,y
    sta cp_bit
    lda shot_y,x
    sta cp_y
    jsr cr_cell_pointer
    ldy #0
    lda (map_a),y
    cmp #144
    bcs cr_merge
    cmp #128
    beq cr_allocate
    cmp #132
    bcc cr_wall
    lda #4
    jmp cr_contact
cr_wall:
    lda #1
    jmp cr_contact
cr_allocate:
    lda #128
    jsr cr_save_cell
    ldy #0
    lda cp_next
    cmp #160
    bcc +
    inc crowd_overflow
    lda #5
    jmp cr_contact
+
    sta (map_a),y
    inc cp_next
    jmp cr_glyph_ready
cr_merge:
    inc crowd_merges
    bne +
    inc crowd_merges+1
+
cr_glyph_ready:
    asl
    asl
    asl
    sta cp_offset
    lda cp_y
    and #7
    clc
    adc cp_offset
    tay
    lda (dstptr),y
    ora cp_bit
    sta (dstptr),y
    tya
    ldy front
    beq cr_save_b
    sta crowd_clear_a,x
    jmp cr_point_saved
cr_save_b:
    sta crowd_clear_b,x
cr_point_saved:
    inc cp_count
    jmp cr_next_shot
cr_contact:
    sta shot_reason,x
    cmp #3
    beq cr_respawn
    inc cp_hits
cr_respawn:
    inc cp_spawns
    txa
    and #7
    tay
    iny
    lda crowd_x,y
    clc
    adc #4
    sta shot_x,x
    lda crowd_y,y
    clc
    adc #4
    sta shot_y,x
    txa
    clc
    adc cp_heading
    and #15
    sta shot_dir,x
    lda #128
    ldy front
    beq +
    sta crowd_clear_a,x
    jmp cr_next_shot
+
    sta crowd_clear_b,x
cr_next_shot:
    dex
    bmi cr_shots_done
    jmp cr_shot
cr_shots_done:
    clc
    lda collisions
    adc cp_hits
    sta collisions
    lda collisions+1
    adc #0
    sta collisions+1
    clc
    lda crowd_respawns
    adc cp_spawns
    sta crowd_respawns
    lda crowd_respawns+1
    adc #0
    sta crowd_respawns+1
    lda cp_hits
    beq +
    lda #255
    sta ui_dirty
+
    lda cp_count
    cmp crowd_peak_drawn
    bcc +
    sta crowd_peak_drawn
+
    lda cp_next
    sec
    sbc #144
    cmp crowd_peak_glyphs
    bcc +
    sta crowd_peak_glyphs
+
    rts
