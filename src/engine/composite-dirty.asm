; Keep each cached view's accumulated changed world rectangle. Camera-only
; frames reuse matrices; actor changes patch cells instead of copying 594.
c_note_rect:
    ; Input s_base_x/y and s_size. Bounds are world-cell coordinates with
    ; exclusive right/bottom edges. Include y-1 because pairs straddle rows.
    ; Merge into EACH valid cached view: different pages may be several
    ; world generations apart. Never discard a page's pending changes.
    lda s_base_x
    clc
    adc s_size
    sta c_dirty_right
    lda s_base_y
    clc
    adc s_size
    sta c_dirty_bottom
    lda s_base_y
    sec
    sbc #1
    sta c_dirty_top
    ldx #3
c_note_cache:
    lda c_mat_valid,x
    beq c_note_next
    lda c_mat_dirty,x
    bne c_note_merge
    lda s_base_x
    sta c_dirty_x0,x
    lda c_dirty_right
    sta c_dirty_x1,x
    lda c_dirty_top
    sta c_dirty_y0,x
    lda c_dirty_bottom
    sta c_dirty_y1,x
    inc c_mat_dirty,x
    bne c_note_next
c_note_merge:
    lda s_base_x
    cmp c_dirty_x0,x
    bcs +
    sta c_dirty_x0,x
+
    lda c_dirty_right
    cmp c_dirty_x1,x
    bcc +
    sta c_dirty_x1,x
+
    lda c_dirty_top
    cmp c_dirty_y0,x
    bcs +
    sta c_dirty_y0,x
+
    lda c_dirty_bottom
    cmp c_dirty_y1,x
    bcc c_note_next
    sta c_dirty_y1,x
c_note_next:
    dex
    bpl c_note_cache
    rts

c_patch_matrix:
    ; X = cache slot, c_mat_index saves it across scratch-register use.
    ; Caller guarantees this page is hidden. Clip the accumulated world
    ; rectangle to the 33x18 fetched cells, then copy only that intersection.
    ; An offscreen change still advances the cache generation without stores.
    lda #0
    sta c_patch_full
    lda c_mat_dirty,x
    bne +
    rts
+
    lda c_dirty_x0,x
    cmp coarse_x
    bcs +
    lda coarse_x
+
    sta c_patch_x
    lda coarse_x
    clc
    adc #33
    cmp c_dirty_x1,x
    bcc +
    lda c_dirty_x1,x
+
    sec
    sbc c_patch_x
    beq c_patch_no_width
    bcs +
c_patch_no_width:
    ; No visible intersection is a completed repair, not deferred work.
    ; Leaving dirty set here would starve all future-view preparation.
    jmp c_patch_empty
+
    sta c_patch_width
    lda c_dirty_y0,x
    cmp coarse_y
    bcs +
    lda coarse_y
+
    sta c_patch_y
    lda coarse_y
    clc
    adc #18
    cmp c_dirty_y1,x
    bcc +
    lda c_dirty_y1,x
+
    sta c_patch_end
    cmp c_patch_y
    beq c_patch_empty
    bcc c_patch_empty
    ; A long-unused page may have accumulated most of the viewport. The
    ; generic patch loop costs more per cell than the unrolled full copy.
    ; Cap it at 192 cells; leave its dirty flag intact until a copy succeeds.
    sec
    sbc c_patch_y
    tax
    lda #0
c_patch_area:
    clc
    adc c_patch_width
    cmp #193
    bcs c_patch_too_large
    dex
    bne c_patch_area
    ldx c_mat_index
    lda #0
    sta c_mat_dirty,x
    lda c_front_back
    asl
    asl
    ora #$40
    ldx c_bank_back
    bne +
    ora #$80
+
    sta c_patch_bank
c_patch_row:
    ldx c_patch_y
    lda cache_lo,x
    clc
    adc c_patch_x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    txa
    sec
    sbc coarse_y
    tax
    lda c_patch_x
    sec
    sbc coarse_x
    sta c_patch_local_x
    lda screen_lo,x
    sec
    sbc #1
    clc
    adc c_patch_local_x
    sta dstptr
    ; screen_lo is column 4, and the added local X can cross a page.
    lda screen_hi,x
    adc #0
    sec
    sbc #$44
    clc
    adc c_patch_bank
    sta dstptr+1
    ldy #0
c_patch_cell:
    lda (srcptr),y
    sta (dstptr),y
    iny
    cpy c_patch_width
    bne c_patch_cell
    inc c_patch_y
    lda c_patch_y
    cmp c_patch_end
    bne c_patch_row
c_patch_empty:
    ldx c_mat_index
    lda #0
    sta c_mat_dirty,x
    rts
c_patch_too_large:
    lda #1
    sta c_patch_full
    rts
c_mat_index: !byte 0
c_mat_dirty: !fill 4,0
c_dirty_x0: !fill 4,0
c_dirty_x1: !fill 4,0
c_dirty_y0: !fill 4,0
c_dirty_y1: !fill 4,0
c_dirty_right: !byte 0
c_dirty_bottom: !byte 0
c_dirty_top: !byte 0
c_patch_x: !byte 0
c_patch_y: !byte 0
c_patch_end: !byte 0
c_patch_width: !byte 0
c_patch_bank: !byte 0
c_patch_local_x: !byte 0
c_patch_full: !byte 0
