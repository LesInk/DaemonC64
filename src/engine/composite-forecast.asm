; Advance to the next event that can change a matrix key. Camera velocity
; is constant between 64-step script reversals, so adding N pixels is
; exactly equivalent to N one-pixel projections. Stop at reversals and at
; the horizon too; never skip a coarse-cell or VIC font-bank transition.
c_advance_forecast_event:
    lda c_future_x
    and #7
    sta c_fore_phase
    lda c_look_step
    and #64
    bne c_fore_left_distance
    lda #8
    sec
    sbc c_fore_phase
    jmp c_fore_x_distance
c_fore_left_distance:
    lda c_fore_phase
    clc
    adc #1
c_fore_x_distance:
    sta c_fore_jump
    lda scenario
    cmp #7
    bne c_fore_flip_distance
    lda c_future_y
    and #7
    sta c_fore_phase
    lda c_look_step
    asl
    eor c_look_step
    and #128
    bne c_fore_up_distance
    lda c_fore_phase
    cmp #2
    bcc c_fore_down_low
    lda #8
    bne c_fore_down_subtract
c_fore_down_low:
    lda #2
c_fore_down_subtract:
    sec
    sbc c_fore_phase
    jmp c_fore_y_distance
c_fore_up_distance:
    lda c_fore_phase
    cmp #2
    bcs c_fore_up_high
    clc
    adc #1
    jmp c_fore_y_distance
c_fore_up_high:
    sec
    sbc #1
c_fore_y_distance:
    cmp c_fore_jump
    bcs c_fore_flip_distance
    sta c_fore_jump
c_fore_flip_distance:
    lda c_look_step
    and #63
    eor #63
    clc
    adc #1
    cmp c_fore_jump
    bcs +
    sta c_fore_jump
+
    lda c_look_count
    cmp c_fore_jump
    bcs +
    sta c_fore_jump
+
    lda c_look_step
    and #64
    bne c_fore_move_left
    lda c_future_x
    clc
    adc c_fore_jump
    jmp c_fore_store_x
c_fore_move_left:
    lda c_future_x
    sec
    sbc c_fore_jump
c_fore_store_x:
    sta c_future_x
    lda scenario
    cmp #7
    bne c_fore_step_done
    lda c_look_step
    asl
    eor c_look_step
    and #128
    bne c_fore_move_up
    lda c_future_y
    clc
    adc c_fore_jump
    jmp c_fore_store_y
c_fore_move_up:
    lda c_future_y
    sec
    sbc c_fore_jump
c_fore_store_y:
    sta c_future_y
c_fore_step_done:
    lda c_look_step
    clc
    adc c_fore_jump
    sta c_look_step
    lda c_look_count
    sec
    sbc c_fore_jump
    sta c_look_count
    rts
c_fore_jump: !byte 1
c_fore_phase: !byte 0
