; Paint complete rectangles: each shared vertical edge is encoded once.
c_paint_rect:
    ; Build a compact width*height array from the padded 3x3 shape map.
    ; Rows of final pair codes can then be emitted without transient edges.
    lda #0
    sta s_row
    sta c_rect_index
c_shape_row:
    lda #0
    sta s_col
c_shape_cell:
    jsr c_component
    ldx c_rect_index
    lda s_code
    sta c_rect_glyphs,x
    inc c_rect_index
    inc s_col
    lda s_col
    cmp s_size
    bne c_shape_cell
    inc s_row
    lda s_row
    cmp s_size
    bne c_shape_row
    jmp c_write_rect
c_restore_rect:
    ; Same writer, different source: saved base glyphs below this actor.
    ; This path is used only while the underlay remains valid; intersecting
    ; pickup/drop changes force the slower ground-layer lookup instead.
    lda s_size
    sta c_rect_countdown
    lda #0
    sta c_rect_index
c_restore_copy_row:
    ldy s_size
c_restore_copy_cell:
    ldx c_under_index
    lda c_underlay,x
    ldx c_rect_index
    sta c_rect_glyphs,x
    inc c_under_index
    inc c_rect_index
    dey
    bne c_restore_copy_cell
    dec c_rect_countdown
    bne c_restore_copy_row
c_write_rect:
    ; First repair the row ABOVE the shape, keeping its existing upper
    ; glyph. Interior pairs come directly from adjacent new shape rows.
    ; The last row keeps its existing lower glyph. Thus every affected
    ; vertical edge is encoded once, and complete pictures remain intact.
    lda #COMPOSITE_PAIRS
    sta c_temp_count
    lda s_base_x
    sta g_tx
    lda s_base_y
    sec
    sbc #1
    sta g_ty
    jsr s_cache_pointer
    lda #0
    sta c_rect_index
    sta s_col
c_rect_top:
    ldy s_col
    lda (map_a),y
    tax
    lda c_upper,x
    tax
    ldy s_col
    lda c_rect_glyphs,y
    jsr c_lookup
    ldy s_col
    sta (map_a),y
    inc s_col
    lda s_col
    cmp s_size
    bne c_rect_top
    lda #0
    sta s_row
c_rect_row:
    inc g_ty
    jsr s_cache_pointer
    lda #0
    sta s_col
c_rect_cell:
    ldy s_col
    lda (map_a),y
    tax
    lda c_capture
    beq c_rect_not_capture
    lda c_upper,x
    ldy c_under_index
    sta c_underlay,y
    inc c_under_index
c_rect_not_capture:
    ; Capture before overwriting this cell's pair: the old upper glyph is
    ; the actor's actual ground layer. The row above did not change it.
    lda s_row
    clc
    adc #1
    cmp s_size
    beq c_rect_bottom
    lda c_rect_index
    clc
    adc s_size
    tay
    lda c_rect_glyphs,y
    jmp c_rect_pair
c_rect_bottom:
    lda c_lower,x
c_rect_pair:
    pha
    ldx c_rect_index
    lda c_rect_glyphs,x
    tax
    pla
    jsr c_lookup
    ldy s_col
    sta (map_a),y
    inc c_rect_index
    inc s_col
    lda s_col
    cmp s_size
    bne c_rect_cell
    inc s_row
    lda s_row
    cmp s_size
    bne c_rect_row
    lda #0
    sta c_capture
    rts
c_rect_index: !byte 0
c_rect_countdown: !byte 0
c_rect_glyphs: !fill 9,0
