!source "build/stress/assets/composite-count.asm"
!if (CREATURE_COUNT+ITEM_COUNT+1)>8 { !error "Composite color dirty mask supports eight object records" }
; COMPOSITE renderer -- included only by the richer-art stress target.
;
; A world cell holds a vertical PAIR code, not a raw character. Each code
; identifies two base glyphs; the eight resident fonts select eight pixel
; slices through that pair. Horizontal motion uses D016 fine scrolling.
; This avoids rebuilding an entire charset every video frame.
;
; Ownership rules (main loop versus raster IRQ):
;   c_bank_front/front: the matrix currently visible to the VIC.
;   c_bank_back/c_front_back: a prepared matrix selected by the main loop.
;   c_color_front: program describing colors physically in color RAM.
;   c_color_commit: program associated with the pending matrix publication.
;   c_color_back: most recently found/built program, possibly a FUTURE view.
; The IRQ may publish commit; it must never publish back just because the
; forecaster happened to visit a later camera position last.
;
; Four matrix cache slots are bank1 pages 0/1, then bank3 pages 0/1.
; valid=0 means empty, 1 means resident, 2 means partially prepared.
; Matrix freshness is an accumulated dirty rectangle; color freshness is
; one bit per object record. Byte generations are diagnostic stamps and
; may wrap; they are never the only proof that cached data is current.
; Six color programs occupy $0200/$0400/$0600/$3a00/$6200/$6400. Color RAM is
; shared by both VIC banks, so it needs explicit clearing/redrawing.
; All scratch registers and pointers are volatile unless noted otherwise.
c_init:
    ; One-time initialization: bank 1 needs cleared matrices and copies of
    ; the effect images. Bank 3's matrices/fonts arrive in the asset PRG.
    lda #0
    tax
c_clear_matrix:
!for page,0,2 { sta $4000+page*256,x }
    inx
    bne c_clear_matrix
    ldx #31
c_clear_matrix_tail:
    sta $4300,x
    dex
    bpl c_clear_matrix_tail
    ; Both VIC banks need the same eight effect images.
    lda #<c_effect_art
    sta srcptr
    lda #>c_effect_art
    sta srcptr+1
    ldx #0
c_copy_effect:
    lda c_sprite_lo,x
    sta dstptr
    lda c_sprite_hi,x
    sta dstptr+1
    ldy #0
c_copy_effect_byte:
    lda (srcptr),y
    sta (dstptr),y
    iny
    cpy #64
    bne c_copy_effect_byte
    clc
    lda srcptr
    adc #64
    sta srcptr
    bcc +
    inc srcptr+1
+
    inx
    cpx #8
    bne c_copy_effect
    rts
c_reset:
    ; Scenario reset runs outside the measured interval with IRQs disabled.
    ; Reset generated programs before their cached operands/row JMPs are used.
    ; $d2/$d3 are their private color-RAM pointer; $d4/$d5 select clear/draw.
    lda #0
    sta glyph_phase
    lda #7
    sta fine_front
    sta fine_back
    lda #15
    sta $d4
    lda #0
    sta $d5
    ldx #0
c_copy_color_template:
    lda c_color_template,x
    sta $0200,x
    sta $0400,x
    sta $0600,x
    sta $3a00,x
    sta $6200,x
    sta $6400,x
    lda c_color_template+$100,x
    sta $0300,x
    sta $0500,x
    sta $0700,x
    sta $3b00,x
    sta $6300,x
    sta $6500,x
    inx
    bne c_copy_color_template
    lda #0

    lda #0
    sta c_fault
    sta c_late_publications
    sta c_late_publications+1
    sta c_world_gen
    sta c_capture
    lda #1
    sta c_moved
    lda #0
    sta c_probe_mask
    sta c_color_front
    sta c_color_back
    sta c_tag_valid
    sta c_tag_valid+1
    sta c_tag_valid+2
    sta c_tag_valid+3
    sta c_tag_valid+4
    sta c_tag_valid+5
    lda #255
    ldx #5
c_reset_color_dirty:
    sta c_tag_dirty,x
    dex
    bpl c_reset_color_dirty
    lda #0
    ldx #3
c_reset_matrix_tags:
    sta c_mat_valid,x
    dex
    bpl c_reset_matrix_tags
    lda #255
    sta c_tag_gen
    sta c_tag_gen+1
    sta c_tag_gen+2
    sta c_tag_gen+3
    sta c_tag_gen+4
    sta c_tag_gen+5
    ldx #(CREATURE_COUNT+ITEM_COUNT+1)*6-1
c_reset_record_tags:
    sta c_record_x,x
    dex
    bpl c_reset_record_tags
    ldx #0
    lda #12
c_reset_colors:
!for page,0,3 { sta $d800+page*256,x }
    inx
    bne c_reset_colors
    rts

c_component:
    ; Input: c_shape, s_row/s_col. Output: s_code = one BASE glyph ID.
    ; Shape maps are padded to 3x3; footprint size controls how much is read.
!if REPEAT_COMPOSITE {
    lda c_shape
    asl
    asl
    asl
    clc
    adc c_shape
    tax
    lda c_shapes,x
    sta s_code
    rts
}
    lda c_shape
    asl
    asl
    asl
    clc
    adc c_shape
    sta g_tmp
    lda s_row
    asl
    clc
    adc s_row
    adc g_tmp
    adc s_col
    tax
    lda c_shapes,x
    sta s_code
    rts
c_ground_component:
    ; Ground lookup uses separate row/column scratch so restoring treasure
    ; cannot destroy the actor rectangle iterator currently walking over it.
    lda c_ground_shape
    asl
    asl
    asl
    clc
    adc c_ground_shape
    sta g_tmp
    lda c_ground_row
    asl
    clc
    adc c_ground_row
    adc g_tmp
    adc c_ground_col
    tax
    lda c_shapes,x
    sta s_code
    rts

; Map a base-glyph pair to a resident precomputed font character.
c_lookup:
    ; Input X = upper glyph, A = lower glyph. Output A = pair code, Y = 0.
    ; The 32x32 lookup is sparse: only geometry-legal pairs have resident
    ; font images. During a multi-cell repair an intermediate pair may be
    ; illegal even though the completed shape is valid. Temporary codes
    ; retain its two glyph IDs until the rest of the rectangle is repaired;
    ; they must never survive into a published screen matrix.
    sta c_save_y
    txa
    lsr
    lsr
    lsr
    clc
    adc #>c_pair_lookup
    sta srcptr+1
    txa
    asl
    asl
    asl
    asl
    asl
    sta srcptr
    ldy c_save_y
    lda (srcptr),y
    cmp #255
    bne +
    ldy c_temp_count
    cpy #255
    bcs c_lookup_overflow
    txa
    sta c_upper,y
    lda c_save_y
    sta c_lower,y
    tya
    inc c_temp_count
+
    ldy #0
    rts
c_lookup_overflow:
    inc c_fault
    lda #0
    ldy #0
    rts
c_set_cell:
    ; Slow fallback for individual cells/uncached ground restoration.
    ; Replacing base glyph (x,y) changes pair (x,y) AND pair (x,y-1).
    ; c_capture additionally remembers the glyph underneath a moving actor.
    jsr s_cache_pointer
    lda (map_a),y
    tax
    lda c_capture
    beq c_no_ground_capture
    txa
    tay
    lda c_upper,x
    pha
    ldx c_under_index
    pla
    sta c_underlay,x
    inc c_under_index
    tya
    tax
    ldy #0
c_no_ground_capture:
    lda c_lower,x
    ldx s_code
    jsr c_lookup
    sta (map_a),y
    dec g_ty
    jsr s_cache_pointer
    lda (map_a),y
    tax
    lda c_upper,x
    tax
    lda s_code
    jsr c_lookup
    sta (map_a),y
    inc g_ty
    rts

c_render:
    ; Main-loop matrix selection. Clean view hits need no copy.
    ; A stale hidden matrix at the same coarse view can be patched using
    ; its accumulated dirty rectangle. Small visible-matrix repairs are
    ; scheduled for the HUD IRQ, after the playfield's final fetch. Larger
    ; changes use the hidden page. Partial future views finish remaining
    ; rows and repair intervening object changes before they can publish.
    lda #0
    sta c_matrix_hit
    lda glyph_phase
    cmp #2
    lda #0
    bcs +
    lda #2
+
    sta c_bank_back
    cmp #2
    beq c_matrix_bank1
    lda #2
    bne c_matrix_bank
c_matrix_bank1:
    lda #0
c_matrix_bank:
    sta c_mat_base
    tax
    ldy #2
c_find_matrix:
    lda c_mat_valid,x
    bne +
    jmp c_next_matrix
+
    lda c_mat_x,x
    cmp coarse_x
    beq +
    jmp c_next_matrix
+
    lda c_mat_y,x
    cmp coarse_y
    beq +
    jmp c_next_matrix
+
    txa
    and #1
    sta c_front_back
    stx c_mat_index
    lda step_count
    sta c_mat_use,x
    lda c_mat_valid,x
    cmp #2
    bne +
    jsr c_finish_staged_matrix
    ldx c_mat_index
+
    ; Dirty rectangles are the freshness proof; the byte stamp can wrap.
    lda c_mat_dirty,x
    bne c_matrix_stale
    lda c_world_gen
    sta c_mat_gen,x
    jmp c_matrix_current
c_matrix_stale:
    lda c_bank_back
    cmp c_bank_front
    bne c_patch_safe
    lda c_front_back
    cmp front
    bne c_patch_safe
    jsr c_plan_live_patch
    bcc c_next_matrix
    jmp c_matrix_current
c_patch_safe:
    jsr c_patch_matrix
    lda c_patch_full
    beq +
    jmp c_copy_new_matrix
+
    ldx c_mat_index
    lda c_world_gen
    sta c_mat_gen,x
c_matrix_current:
    inc c_matrix_hit
    jmp c_render_colors
c_next_matrix:
    inx
    dey
    beq +
    jmp c_find_matrix
+
c_copy_new_matrix:
    lda front
    eor #1
    sta c_front_back
    ora c_mat_base
    tax
    lda step_count
    sta c_mat_use,x
    lda #0
    sta c_mat_dirty,x
    lda #1
    sta c_mat_valid,x
    lda c_world_gen
    sta c_mat_gen,x
    lda coarse_x
    sta c_mat_x,x
    lda coarse_y
    sta c_mat_y,x
    lda #0
    sta c_row_start
    lda #18
    sta c_row_count
    sta c_mat_row,x
    jsr c_copy_matrix_rows
c_render_colors:
!if GRID_PROFILE { +grid_stamp 10 }
    jsr c_build_colors
!if GRID_PROFILE { +grid_stamp 12 }
    rts

; Copy c_row_count rows starting at c_row_start, into the selected hidden
; matrix at the supplied coarse view. Used by full and staged preparation.
; X carries the destination offset; row carries advance the kernel page.
c_copy_matrix_rows:
    lda coarse_y
    clc
    adc c_row_start
    and #127
    tax
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    ldx c_row_start
    lda screen_lo,x
    sec
    sbc #1
    sta c_row_offset
    lda screen_hi,x
    sec
    sbc #$44
    sta c_row_page
    lda c_front_back
    asl
    asl
    ora c_row_page
    ldx c_bank_back
    bne +
    ora #8
+
    sta c_render_kernel+1
    lda c_row_count
    sta row_index
    clc
    adc c_rows_copied
    sta c_rows_copied
    ldx c_row_offset
c_render_row:
c_render_kernel:
    ldy #0
    lda c_copy_lo,y
    sta c_copy_call+1
    lda c_copy_hi,y
    sta c_copy_call+2
    ldy coarse_x
c_copy_call:
    jsr c_copy_0
    dec row_index
    beq c_full_matrix_done
    txa
    clc
    adc #40
    tax
    bcc +
    inc c_render_kernel+1
+
    lda srcptr
    eor #128
    sta srcptr
    bmi c_render_row
    inc srcptr+1
    lda srcptr+1
    and #$bf
    sta srcptr+1
    jmp c_render_row
c_full_matrix_done:
    rts

; Mandatory use of a partial matrix finishes only its remaining rows.
; Dirty bounds accumulated since the first batch are patched afterwards.
c_finish_staged_matrix:
    lda c_mat_row,x
    sta c_row_start
    lda #18
    sec
    sbc c_row_start
    sta c_row_count
    beq +
    inc c_frame_builds
    jsr c_copy_matrix_rows
    ldx c_mat_index
+
    lda #18
    sta c_mat_row,x
    lda #1
    sta c_mat_valid,x
    rts
c_mat_row: !fill 4,0
c_row_start: !byte 0
c_row_count: !byte 18
c_row_offset: !byte 83
c_row_page: !byte 0
c_rows_copied: !byte 0

; Compile short color programs. A rectangle's tiles all receive its own tint.
c_build_colors:
    ; Find a complete palette program with no dirty records, then a stale
    ; program for the same view. Only changed actor/item records are repaired.
    ; Otherwise clone the physical program when useful, or rebuild a view.
    ; front and commit are protected: their code still describes colors
    ; that must be erased or published at the next top-border interrupt.
    ldx #0
c_find_color_cache:
    lda c_tag_valid,x
    cmp #1
    bne c_next_color_cache
    lda c_tag_dirty,x
    bne c_next_color_cache
    lda c_tag_x,x
    cmp coarse_x
    bne c_next_color_cache
    lda c_tag_y,x
    cmp coarse_y
    bne c_next_color_cache
    stx c_color_back
    lda step_count
    sta c_color_use,x
    lda c_world_gen
    sta c_tag_gen,x
    lda #0
    ldy c_optional_color
    beq +
    lda c_look_views
+
    sta c_color_priority,x
    rts
c_next_color_cache:
    inx
    cpx #6
    bne c_find_color_cache
    ; Reuse a stale program for this view before cloning another view.
    ldx #0
c_prefer_color_view:
    cpx c_color_front
    beq c_prefer_next
    cpx c_color_commit
    beq c_prefer_next
c_prefer_uncommitted:
    lda c_tag_valid,x
    beq c_prefer_next
    cmp #2
    beq c_prefer_color_match
    lda c_tag_dirty,x
    beq c_prefer_next
c_prefer_color_match:
    lda c_tag_x,x
    cmp coarse_x
    bne c_prefer_next
    lda c_tag_y,x
    cmp coarse_y
    bne c_prefer_next
    stx c_color_back
    jmp c_color_chosen
c_prefer_next:
    inx
    cpx #6
    bne c_prefer_color_view
    lda #0
    sta c_oldest_age
    lda #255
    sta c_color_candidate
    ldx #0
c_choose_color_cache:
    ; Reclaim least recently used optional work, rather than the first
    ; available slot. Reclaiming a near-future layout creates repeated work
    ; precisely when diagonal X/Y boundaries arrive on adjacent frames.
    cpx c_color_front
    beq c_choose_next
    ; back is only the last lookup result, not an owner. Protecting it
    ; would pin the farthest forecast and evict the nearer one instead.
    cpx c_color_commit
    beq c_choose_next
    lda c_tag_valid,x
    beq c_choose_ok
    lda step_count
    sec
    sbc c_color_use,x
    cmp #64
    bcc +
    lda #63
+
    asl
    asl
    ora c_color_priority,x
    cmp c_oldest_age
    bcc c_choose_next
    sta c_oldest_age
    stx c_color_candidate
    jmp c_choose_next
c_choose_ok:
    stx c_color_back
    jmp c_color_chosen
c_choose_next:
    inx
    cpx #6
    bne c_choose_color_cache
    ldx c_color_candidate
    cpx #255
    bne c_choose_ok
    inc c_fault
    rts
c_color_chosen:
    lda c_optional_color
    beq +
    jmp c_build_optional_color
+
    lda #0
    sta c_force_records
    lda c_tag_valid,x
    cmp #2
    bne +
    lda c_tag_force,x
    beq +
    lda #1
    sta c_force_records
    jmp c_record_reuse
+
    lda coarse_x
    cmp c_tag_x,x
    bne c_force_colors
    lda coarse_y
    cmp c_tag_y,x
    beq c_record_reuse
c_force_colors:
    inc c_force_records
    inc c_frame_builds
    lda #255
    sta c_tag_dirty,x
    ldy c_color_front
    lda c_tag_x,y
    cmp coarse_x
    bne c_record_reuse
    lda c_tag_y,y
    cmp coarse_y
    bne c_record_reuse
    jsr c_clone_front
    lda #0
    sta c_force_records
    ldx c_color_back
c_record_reuse:
    lda #1
    sta c_tag_valid,x
    lda c_world_gen
    sta c_tag_gen,x
    lda step_count
    sta c_color_use,x
    lda #0
    sta c_color_priority,x
    lda coarse_x
    sta c_tag_x,x
    lda coarse_y
    sta c_tag_y,x
    lda c_color_buffer_hi,x
    sta c_buffer_hi
    lda #0
    sta dstptr
    sta c_record
c_compile_all_records:
    lda #0
    sta c_record
c_compile_dirty_next:
    ldx c_record
    lda bit_masks,x
    ldx c_color_back
    and c_tag_dirty,x
    beq c_compile_record_clean
    jsr c_compile_one_record
    jsr c_clear_color_record
c_compile_record_clean:
    inc c_record
    lda c_record
    cmp #(ITEM_COUNT+CREATURE_COUNT+1)
    bne c_compile_dirty_next
c_color_program_complete:
    ldx c_color_back
    lda #1
    sta c_tag_valid,x
    lda #0
    sta c_tag_force,x
    lda c_world_gen
    sta c_tag_gen,x
    rts

; State 2 is private/incomplete; state 1 with no dirty bits is publishable.
; A forecast gets at most one dirty object record per service. Every world
; mutation marks its record in ALL layouts, so a prepared view can repair
; a moved creature without restarting or rescanning unchanged objects.
c_build_optional_color:
    lda c_tag_valid,x
    cmp #2
    bne c_optional_start
    lda c_tag_x,x
    cmp coarse_x
    bne c_optional_start
    lda c_tag_y,x
    cmp coarse_y
    beq c_optional_resume
c_optional_start:
    lda #1
    sta c_tag_force,x
    lda c_tag_valid,x
    beq c_optional_new_view
    lda c_tag_x,x
    cmp coarse_x
    bne c_optional_new_view
    lda c_tag_y,x
    cmp coarse_y
    bne c_optional_new_view
    lda #0
    sta c_tag_force,x
    beq c_optional_tag
c_optional_new_view:
    lda #255
    sta c_tag_dirty,x
c_optional_tag:
    lda coarse_x
    sta c_tag_x,x
    lda coarse_y
    sta c_tag_y,x
    lda #2
    sta c_tag_valid,x
c_optional_resume:
    lda step_count
    sta c_color_use,x
    lda c_look_views
    sta c_color_priority,x
    lda c_tag_force,x
    sta c_force_records
    lda c_color_buffer_hi,x
    sta c_buffer_hi
    ldy #0
c_optional_find_record:
    lda bit_masks,y
    and c_tag_dirty,x
    bne c_optional_record_found
    iny
    cpy #(ITEM_COUNT+CREATURE_COUNT+1)
    bne c_optional_find_record
    jmp c_color_program_complete
c_optional_record_found:
    sty c_record
    jsr c_compile_one_record
    jsr c_clear_color_record
    lda #1
    sta c_optional_didwork
    lda c_tag_dirty,x
    bne +
    jmp c_color_program_complete
+
    rts

c_color_rect:
    ; One logical object record: world origin, footprint, presence, tint.
    ; Metadata equality lets unchanged records retain their patched code.
    ; A view change forces coordinate repair even if the object stood still.
!if WRONG_COMPOSITE_COLOR { lda #1 }
    sta c_tint
    ldy c_color_back
    lda c_record_offsets,y
    clc
    adc c_record
    tax
c_record_slot:
    lda c_force_records
    bne c_update_record
    lda c_record_x,x
    cmp s_base_x
    bne c_update_record
    lda c_record_y,x
    cmp s_base_y
    bne c_update_record
    lda c_record_hidden,x
    cmp c_hidden
    bne c_update_record
    lda c_record_tint,x
    cmp c_tint
    bne c_update_record
    rts
c_update_record:
    lda s_base_x
    sta c_record_x,x
    lda s_base_y
    sta c_record_y,x
    lda c_hidden
    sta c_record_hidden,x
    lda c_tint
    sta c_record_tint,x
    ldx c_record
    lda c_entry_lo,x
    sta dstptr
    lda c_entry_hi,x
    clc
    adc c_buffer_hi
    sta dstptr+1
    lda c_hidden
    bne c_hide_rect
    lda s_base_x
    sec
    sbc coarse_x
    sta c_x
    clc
    adc s_size
    beq c_hide_rect
    bmi c_hide_rect
    lda c_x
    cmp #33
    bcc c_x_visible
    cmp #128
    bcc c_hide_rect
c_x_visible:
    lda s_base_y
    sec
    sbc coarse_y
    sec
    sbc #1
    sta c_y
    clc
    adc s_size
    adc #1
    beq c_hide_rect
    bmi c_hide_rect
    lda c_y
    cmp #18
    bcc c_y_visible
    cmp #128
    bcc c_hide_rect
c_y_visible:
    jmp c_show_rect
c_hide_rect:
    ; CLV in the dispatcher makes BVC skip the entire record.
    ldy #0
    lda #$50
    sta (dstptr),y
    rts
c_show_rect:
    ; See composite_art.color_templates. A visible record falls through
    ; BVS, sets its color pointer (+3/+7) and tint (+11), then tests rows.
    ldy #0
    lda #$70
    sta (dstptr),y
    lda c_y
    clc
    adc #3
    tax
    lda c_x
    bmi c_negative_x
    lda #0
    beq c_have_sign
c_negative_x:
    lda #255
c_have_sign:
    sta c_sign
    lda c_row_lo,x
    clc
    adc c_x
    ldy #3
    sta (dstptr),y
    lda c_row_hi,x
    adc c_sign
    ldy #7
    sta (dstptr),y
    lda c_tint
    ldy #11
    sta (dstptr),y

; Side margins have blank glyphs. Vertically, BVC skips clipped rows to
; protect the header and HUD. The first row is shared with the tile above:
; BCC skips it at phase zero, when no object pixels reach that cell.
; Lower rows use BVS (never taken). Patch only opcodes, never distances.
c_mask_rows:
    lda s_size
    asl
    asl
    clc
    adc #2
    sta c_row_stride
    lda c_y
    sta c_mask_y
    ldx s_size
    inx
    ldy #16
    lda #$90
c_mask_row:
    pha
    lda c_mask_y
    cmp #18
    pla
    bcc +
    lda #$50
+
    sta (dstptr),y
    tya
    clc
    adc c_row_stride
    tay
    inc c_mask_y
    lda #$70
    dex
    bne c_mask_row
    rts
c_row_stride: !byte 0
c_mask_y: !byte 0

; Called in the top-border IRQ before the newly prepared matrix is revealed.
c_apply_colors:
    ; IRQ-only: erase the OLD rectangles to terrain gray, then draw the NEW
    ; rectangles in item/actor layering order. Never clear the whole 1KB
    ; color RAM every frame. $d4/$d5 override tints during the erase pass.
    lda ready
    beq c_colors_done
    lda c_need_color
    bne c_colors_required
    lda c_color_commit
    sta c_color_front
    rts
c_colors_required:
    lda #0
    sta $d4
    lda #12
    sta $d5
    ; Clear the rows actually drawn last time, even across phase 7 -> 0.
    ldx c_color_front
    lda c_color_phase
    jsr c_execute_colors
    lda #15
    sta $d4
    lda #0
    sta $d5
    lda #0
    sta c_need_color
    ldx c_color_commit
    stx c_color_front
    lda s_phase_back
    sta c_color_phase
    jmp c_execute_colors
c_colors_done:
    rts

c_shape: !byte 0
c_ground_shape: !byte 0
c_ground_row: !byte 0
c_ground_col: !byte 0
c_save_y: !byte 0
c_bank_back: !byte 2
c_page: !byte 0
c_shape_sizes: !byte 2,1,2,3,1,2,1,2
c_sprite_lo: !byte <$4f80,<$4fc0,<$5780,<$57c0,<$6700,<$6740,<$6780,<$67c0
c_sprite_hi: !byte >$4f80,>$4fc0,>$5780,>$57c0,>$6700,>$6740,>$6780,>$67c0
c_ptr_bank1: !byte 62,63,94,95,156,157,158,159
c_ptr_bank3: !byte 94,95,126,127,158,159,190,191
c_color_back: !byte 0
c_tint: !byte 0
c_obj: !byte 0
c_left: !byte 0
c_fault: !byte 0
c_actor_colors_table: !byte 1,7,1,5
c_item_colors_table: !byte 12,7,9,2,12
c_copy_lo: !byte <c_copy_0,<c_copy_1,<c_copy_2,<c_copy_3,<c_copy_4,<c_copy_5,<c_copy_6,<c_copy_7,<c_copy_8,<c_copy_9,<c_copy_10,<c_copy_11,<c_copy_12,<c_copy_13,<c_copy_14,<c_copy_15
c_copy_hi: !byte >c_copy_0,>c_copy_1,>c_copy_2,>c_copy_3,>c_copy_4,>c_copy_5,>c_copy_6,>c_copy_7,>c_copy_8,>c_copy_9,>c_copy_10,>c_copy_11,>c_copy_12,>c_copy_13,>c_copy_14,>c_copy_15

c_bank_front: !byte 2

c_temp_count: !byte COMPOSITE_PAIRS

c_x: !byte 0
c_y: !byte 0
c_width: !byte 0
c_height: !byte 0


c_buffer_hi: !byte 2
c_record: !byte 0
c_hidden: !byte 0
c_sign: !byte 0
c_shapes: !binary "build/stress/assets/composite-shapes.bin"
c_row_lo: !for row,-3,17 { !byte <($d800+(row+2)*40+3) }
c_row_hi: !for row,-3,17 { !byte >($d800+(row+2)*40+3) }
!source "build/stress/assets/composite-color-tables.asm"

; X selects the cached layout, A is twice the vertical pixel phase.
; The IRQ owns this jump. Entries are page aligned. LDA/STA/LDY/AND/ORA
; preserve C and V throughout the generated program, including all skips.
c_execute_colors:
    cmp #1
    clv
    lda c_color_buffer_hi,x
    sta c_color_jump+2
c_color_jump:
    jmp $0200
c_color_phase: !byte 0
c_color_buffer_hi: !byte 2,4,6,$3a,$62,$64
c_oldest_age: !byte 0
c_color_candidate: !byte 255
c_optional_color: !byte 0
c_optional_didwork: !byte 0
c_tag_dirty: !fill 6,255
; Eight record bits cover the initial 4 items + 3 creatures + player.
; This is a VISIBLE renderer workload, not the eventual world entity pool.
; Gameplay integration must assign stable world IDs to visible slots and
; preserve off-screen simulation/collision state independently of this mask.
; Initial/new-view programs start all dirty; world mutations OR one bit
; into every layout. A successful record compilation alone clears its bit.
c_tag_force: !fill 6,0
c_initial_colors:
    ldx c_color_back
    stx c_color_front
    stx c_color_commit
    lda #0
    sta c_need_color
    sta c_color_phase
    jmp c_execute_colors
c_world_gen: !byte 0
c_tag_gen: !byte 255,255,255,255,255,255
c_tag_x: !byte 0,0,0,0,0,0
c_tag_y: !byte 0,0,0,0,0,0
c_color_front: !byte 0
c_saved_x: !byte 0
c_saved_y: !byte 0
c_future_x: !byte 0
c_future_y: !byte 0


c_force_records: !byte 0
c_record_x: !fill (CREATURE_COUNT+ITEM_COUNT+1)*6,255
c_record_y: !fill (CREATURE_COUNT+ITEM_COUNT+1)*6,0
c_record_hidden: !fill (CREATURE_COUNT+ITEM_COUNT+1)*6,0
c_defer_colors: !byte 0
c_frame_builds: !byte 0

c_tag_valid: !byte 0,0,0,0,0,0
c_color_use: !fill 6,0
c_color_priority: !fill 6,0

; Reuse an already clipped color program when only object positions changed.
c_clone_front:
    ; Relative skips are independent of the buffer address. Copy just the
    ; branch opcodes, pointer/tint operands and object metadata.
    ldx c_color_front
    lda c_tag_dirty,x
    ldx c_color_back
    sta c_tag_dirty,x
    ldx c_color_front
    lda c_color_buffer_hi,x
    sta srcptr+1
    lda c_record_offsets,x
    sta c_source_base
    ldx c_color_back
    lda c_record_offsets,x
    sta c_dest_base
    lda c_color_buffer_hi,x
    sta dstptr+1
    lda #0
    sta srcptr
    sta dstptr
    jsr c_clone_fields
    lda c_source_base
    clc
    adc #(CREATURE_COUNT+ITEM_COUNT+1)
    tay
    lda c_dest_base
    clc
    adc #(CREATURE_COUNT+ITEM_COUNT+1)
    tax
c_clone_metadata:
    dex
    dey
    lda c_record_x,y
    sta c_record_x,x
    lda c_record_y,y
    sta c_record_y,x
    lda c_record_hidden,y
    sta c_record_hidden,x
    lda c_record_tint,y
    sta c_record_tint,x
    cpx c_dest_base
    bne c_clone_metadata
    rts
c_source_base: !byte 0
c_dest_base: !byte 0
c_front_back: !byte 0
c_mat_base: !byte 0
c_mat_valid: !fill 4,0
c_mat_gen: !fill 4,0
c_mat_x: !fill 4,0
c_mat_y: !fill 4,0
c_mat_use: !fill 4,0

c_color_commit: !byte 0
c_matrix_hit: !byte 0

c_record_tint: !fill (CREATURE_COUNT+ITEM_COUNT+1)*6,0
; Color belongs to each instance. Setters invalidate prepared views.
composite_set_actor_color:
    ; X = instance, A = VIC tint; scratch registers are clobbered.
    and #15
    sta g_actor_color,x
    stx g_tmp
    lda #(ITEM_COUNT+CREATURE_COUNT)
    sec
    sbc g_tmp
    jsr c_mark_color_record
    jmp c_color_changed
composite_set_item_color:
    and #15
    sta g_item_color,x
    stx g_tmp
    lda #ITEM_COUNT-1
    sec
    sbc g_tmp
    jsr c_mark_color_record
c_color_changed:
    ; No matrix glyph changed. Only prepared color records need repair.
    inc c_world_gen
    rts

c_color_seq: !byte 0
c_start_seq: !byte 0
c_end_seq: !byte 0
c_extra_color: !byte 0
c_display_seq: !byte 0
c_capture_seq: !byte 0
c_hold_display: !byte 0
c_late_publications: !word 0

; Inspect every pixel phase and both font banks during scenario warmup.
c_probe_publication:
    lda scenario
    cmp #7
    bne c_probe_done
    lda c_probe_mask
    cmp #255
    beq c_probe_done
    lda s_phase_front
    lsr
    tax
    lda bit_masks,x
    and c_probe_mask
    bne c_probe_done
    lda bit_masks,x
    ora c_probe_mask
    sta c_probe_mask
c_bank_probe_checkpoint:
    rts
c_probe_done:
    rts
c_probe_mask: !byte 0


c_peak_step: !word 0

c_capture_actor_ground:
    ; Cache at most nine base glyphs per actor. Restoring these is cheaper
    ; than re-querying the treasure hash for every cell on every move.
    lda c_moved
    sta c_capture
    beq c_capture_done
    lda #1
    sta c_under_valid,x
    txa
    asl
    asl
    asl
    sta g_tmp
    txa
    clc
    adc g_tmp
    sta c_under_index
c_capture_done:
    rts
c_invalidate_ground:
    ; X = changed item index, A = its previous/new kind. Only overlapping
    ; actor underlays become invalid; unrelated actors keep their caches.
    tay
    lda c_shape_sizes+3,y
    sta c_removed_size
    lda g_item_x,x
    sta c_removed_x
    lda g_item_y,x
    sta c_removed_y
    stx g_tmp
    lda #ITEM_COUNT-1
    sec
    sbc g_tmp
    jsr c_mark_color_record
    ldx #CREATURE_COUNT
c_invalidate_ground_loop:
    lda g_x,x
    clc
    adc g_size,x
    cmp c_removed_x
    bcc c_invalidate_next
    beq c_invalidate_next
    lda c_removed_x
    clc
    adc c_removed_size
    cmp g_x,x
    bcc c_invalidate_next
    beq c_invalidate_next
    lda g_y,x
    clc
    adc g_size,x
    cmp c_removed_y
    bcc c_invalidate_next
    beq c_invalidate_next
    lda c_removed_y
    clc
    adc c_removed_size
    cmp g_y,x
    bcc c_invalidate_next
    beq c_invalidate_next
    lda #0
    sta c_under_valid,x
c_invalidate_next:
    dex
    bpl c_invalidate_ground_loop
    rts
c_underlay: !fill (CREATURE_COUNT+1)*9,0
c_under_valid: !fill CREATURE_COUNT+1,0
c_under_index: !byte 0
c_use_underlay: !byte 0
c_capture: !byte 0
c_moved: !byte 1

c_removed_kind: !byte 1
c_removed_size: !byte 1
c_removed_x: !byte 0
c_removed_y: !byte 0

c_record_offsets: !byte 0,(CREATURE_COUNT+ITEM_COUNT+1),(CREATURE_COUNT+ITEM_COUNT+1)*2,(CREATURE_COUNT+ITEM_COUNT+1)*3,(CREATURE_COUNT+ITEM_COUNT+1)*4,(CREATURE_COUNT+ITEM_COUNT+1)*5
c_look_step: !byte 0
c_look_count: !byte 0
c_need_color: !byte 0
c_check_color_commit:
    ; Normalize equivalent programs to the physical front buffer. An exact
    ; view/generation match needs no color-RAM IRQ work even if its matrix
    ; lives in the other VIC bank or another screen page.
    lda #0
    sta c_need_color
    ldx c_color_commit
    cpx c_color_front
    beq c_color_commit_same
    ldy c_color_front
    lda c_tag_dirty,y
    bne c_color_commit_different
    lda c_tag_gen,x
    cmp c_tag_gen,y
    bne c_color_commit_different
    lda c_tag_x,x
    cmp c_tag_x,y
    bne c_color_commit_different
    lda c_tag_y,x
    cmp c_tag_y,y
    beq c_color_commit_same
c_color_commit_different:
    inc c_need_color
    rts
c_color_commit_same:
    lda c_color_front
    sta c_color_commit
; The coarse view is unchanged. Only entering or leaving phase zero
; changes the number of rows, so phases 1..7 share one color layout.
c_check_fringe:
    lda c_color_phase
    beq c_was_aligned
    lda s_phase_back
    beq c_color_commit_different
    rts
c_was_aligned:
    lda s_phase_back
    bne c_color_commit_different
    rts


!source "src/engine/composite-dirty.asm"
!source "src/engine/composite-stage-find.asm"
!source "src/engine/composite-live.asm"
!source "build/stress/assets/composite-clone.asm"
!source "src/engine/composite-forecast.asm"

!source "src/engine/composite-hud.asm"
