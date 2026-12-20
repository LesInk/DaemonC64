; Find the first not-yet-resident future matrix. A complete stale view is
; left for normal dirty-rectangle repair; only missing geometry is staged.
c_find_stage_matrix:
    ldx c_stage_base
    ldy #2
c_stage_find:
    lda c_mat_valid,x
    beq c_stage_next
    lda c_mat_x,x
    cmp coarse_x
    bne c_stage_next
    lda c_mat_y,x
    cmp coarse_y
    bne c_stage_next
    lda step_count
    sta c_mat_use,x
    lda c_mat_valid,x
    cmp #2
    beq c_stage_continue
    lda c_mat_dirty,x
    beq c_stage_unavailable
    jsr c_live_area_ok
    bcs c_stage_unavailable
    ; A large, long-unused cached view is cheaper to rebuild in batches.
    lda c_stage_bank
    cmp c_bank_front
    bne c_stage_new
    txa
    and #1
    cmp front
    bne c_stage_new
    rts
c_stage_next:
    inx
    dey
    bne c_stage_find
    ; Both pages of an inactive bank are useful. Always choosing front^1
    ; would replace the nearer prepared view with the farther forecast.
    lda #255
    sta c_stage_candidate
    lda #0
    sta c_stage_age
    ldx c_stage_base
    ldy #2
c_stage_choose:
    lda c_stage_bank
    cmp c_bank_front
    bne +
    txa
    and #1
    cmp front
    beq c_stage_choose_next
+
    lda c_stage_bank
    cmp c_bank_back
    bne +
    txa
    and #1
    cmp c_front_back
    beq c_stage_choose_next
+
    lda c_mat_valid,x
    beq c_stage_new
    lda step_count
    sec
    sbc c_mat_use,x
    beq c_stage_choose_next
    cmp c_stage_age
    bcc c_stage_choose_next
    sta c_stage_age
    stx c_stage_candidate
c_stage_choose_next:
    inx
    dey
    bne c_stage_choose
    ldx c_stage_candidate
    cpx #255
    beq c_stage_unavailable
c_stage_new:
    jmp c_start_stage_matrix
c_stage_continue:
    jmp c_copy_stage_matrix
c_stage_unavailable:
    rts
c_stage_age: !byte 0
c_stage_candidate: !byte 255

; At most six rows of ONE future matrix per simulation frame. Current
; matrices stay untouched. c_mat_valid=2 prevents partial publication;
; c_note_rect records world changes while successive batches are prepared.
c_stage_matrix:
    lda c_stage_used
    bne c_stage_no_work
    lda c_defer_colors
    cmp #2
    bcs c_stage_no_work
    lda c_rows_copied
    cmp #15
    bcc +
c_stage_no_work:
    rts
+
    lda c_future_y
    and #7
    cmp #2
    lda #0
    bcc +
    lda #2
+
    sta c_stage_base
    cmp c_stage_last_base
    bne c_stage_new_key
    lda coarse_x
    cmp c_stage_last_x
    bne c_stage_new_key
    lda coarse_y
    cmp c_stage_last_y
    beq c_stage_skip_key
c_stage_new_key:
    lda coarse_x
    sta c_stage_last_x
    lda coarse_y
    sta c_stage_last_y
    lda c_stage_base
    sta c_stage_last_base
    eor #2
    sta c_stage_bank
    jmp c_find_stage_matrix
c_stage_skip_key:
    rts
c_stage_last_x: !byte 0
c_stage_last_y: !byte 0
c_stage_last_base: !byte 0
