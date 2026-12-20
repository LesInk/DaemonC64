; Compile one object record selected by c_record. Layer order is reverse
; items, then reverse actors. Tail-call c_color_rect; scratch registers vary.
c_compile_one_record:
    lda c_record
    cmp #ITEM_COUNT
    bcs c_compile_actor_record
    lda #ITEM_COUNT-1
    sec
    sbc c_record
    tax
    stx g_index
    lda #0
    sta c_hidden
    lda g_item_kind,x
    bne +
    inc c_hidden
    lda #1
+
    jsr s_item_shape
    ldx g_index
    lda g_item_x,x
    sta s_base_x
    lda g_item_y,x
    sta s_base_y
    lda g_item_color,x
    jmp c_color_rect
c_compile_actor_record:
    lda #(CREATURE_COUNT+ITEM_COUNT)
    sec
    sbc c_record
    tax
    jsr s_actor_rect
    lda #0
    sta c_hidden
    lda g_actor_color,x
    jmp c_color_rect

