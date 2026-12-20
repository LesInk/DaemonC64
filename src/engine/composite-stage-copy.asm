c_start_stage_matrix:
    lda step_count
    sta c_mat_use,x
    lda #0
    sta c_mat_row,x
    sta c_mat_dirty,x
    lda #2
    sta c_mat_valid,x
    lda coarse_x
    sta c_mat_x,x
    lda coarse_y
    sta c_mat_y,x
c_copy_stage_matrix:
    stx c_stage_slot
    lda c_bank_back
    pha
    lda c_front_back
    pha
    lda c_stage_bank
    sta c_bank_back
    txa
    and #1
    sta c_front_back
    lda #6
    sta c_row_count
    lda c_live_frame
    bne c_stage_three_rows
    lda c_rows_copied
    cmp #12
    bcc +
c_stage_three_rows:
    lda #3
    sta c_row_count
+
    lda #18
    sec
    sbc c_mat_row,x
    cmp c_row_count
    bcs +
    sta c_row_count
+
    lda c_mat_row,x
    sta c_row_start
    clc
    adc c_row_count
    sta c_mat_row,x
    jsr c_copy_matrix_rows
    ldx c_stage_slot
    lda c_mat_row,x
    cmp #18
    bne +
    lda #1
    sta c_mat_valid,x
    lda c_world_gen
    sta c_mat_gen,x
+
    pla
    sta c_front_back
    pla
    sta c_bank_back
    lda #1
    sta c_stage_used
c_stage_return:
    rts
c_stage_base: !byte 0
c_stage_bank: !byte 2
c_stage_slot: !byte 0
c_stage_used: !byte 0
