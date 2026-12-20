; Forecast camera colors and hidden matrices. Neither partial structure
; is eligible for publication; mandatory use completes and repairs it.
c_prepare_colors:
    ; Large actor frames do simulation only. Smaller moves can share one
    ; color-record repair and a bounded matrix batch. Never copy more than
    ; fifteen bulk rows in a frame; a 12-row foreground job gets only three
    ; background rows. Palette preparation yields on the heavier frames.
    lda c_defer_colors
    cmp #2
    bcs c_prepare_no_background
    lda c_rows_copied
    cmp #15
    bcs c_prepare_no_background
    lda scenario
    cmp #6
    bcs +
c_prepare_no_background:
    rts
+
    lda coarse_x
    sta c_saved_x
    sta c_stage_last_x
    sta c_look_last_x
    lda coarse_y
    sta c_saved_y
    sta c_stage_last_y
    sta c_look_last_y
    lda c_bank_back
    eor #2
    sta c_stage_last_base
    lda camera_x
    sta c_future_x
    lda camera_y
    sta c_future_y
    lda step_count
    sta c_look_step
    lda #12
    sta c_look_count
    lda #0
    sta c_look_views
    lda #3
    sta c_optional_budget
    lda c_rows_copied
    cmp #9
    bcs c_no_optional_colors
    lda c_live_frame
    bne c_no_optional_colors
    lda c_defer_colors
    beq c_optional_normal_budget
    ldx s_actor
    beq c_no_optional_colors
c_optional_normal_budget:
    lda c_defer_colors
    ora c_live_frame
    ora c_frame_builds
    beq +
    lda #1
    sta c_optional_budget
+
    jmp c_optional_budget_ready
c_no_optional_colors:
    lda #0
    sta c_optional_budget
c_optional_budget_ready:
    lda #1
    sta c_optional_color
c_prepare_look:
    jsr c_advance_forecast_event
c_project_coarse:
    lda c_future_x
    lsr
    lsr
    lsr
    sta coarse_x
    lda c_future_y
    lsr
    lsr
    lsr
    sta coarse_y
    jsr c_stage_matrix
    lda coarse_x
    cmp c_look_last_x
    bne c_look_new_view
    lda coarse_y
    cmp c_look_last_y
    beq c_prepare_continue
c_look_new_view:
    inc c_look_views
    lda c_look_views
    cmp #4
    bcs c_prepare_restore
    lda coarse_x
    sta c_look_last_x
    lda coarse_y
    sta c_look_last_y
    lda c_optional_budget
    beq c_prepare_continue
    lda #0
    sta c_optional_didwork
    jsr c_build_colors
    lda c_optional_didwork
    beq c_prepare_continue
    dec c_optional_budget
    beq c_prepare_restore
c_prepare_continue:
    lda c_look_count
    beq c_prepare_restore
    jmp c_prepare_look
c_prepare_restore:
    lda c_saved_x
    sta coarse_x
    lda c_saved_y
    sta coarse_y
    lda #0
    sta c_optional_color
    rts
c_optional_budget: !byte 2
c_look_views: !byte 0
c_look_limit: !byte 4
c_look_last_x: !byte 0
c_look_last_y: !byte 0

