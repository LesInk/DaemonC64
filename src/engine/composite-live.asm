; Small same-view actor changes can use the VISIBLE matrix, provided every
; store happens AFTER its last playfield fetch. The HUD IRQ supplies that
; window. Main-loop waiting makes all wait/IRQ cycles part of the benchmark;
; this is not unmeasured work hidden outside the frame's cost.

; X = cache slot. Carry set when the raw accumulated area is <=128 cells.
; Preserve X/Y: the matrix search still owns those registers on rejection.
c_live_area_ok:
    lda c_dirty_x1,x
    sec
    sbc c_dirty_x0,x
    sta c_live_width
    lda c_dirty_y1,x
    sec
    sbc c_dirty_y0,x
    sta c_live_rows
    lda #0
c_live_area:
    clc
    adc c_live_width
    cmp #129
    bcs c_live_too_large
    dec c_live_rows
    bne c_live_area
    sec
    rts
c_live_too_large:
    clc
    rts
c_plan_live_patch:
    jsr c_live_area_ok
    bcc c_live_return
    stx c_live_slot
    lda coarse_x
    sta c_live_x
    lda coarse_y
    sta c_live_y
    lda c_bank_back
    sta c_live_bank
    lda c_front_back
    sta c_live_page
    lda #1
    sta c_live_pending
    sta c_live_frame
    lda #0
    sta c_live_color_ready
    sec
c_live_return:
    rts
c_wait_live_patch:
    lda c_live_pending
    bne c_wait_live_patch
    rts

; IRQ-only, called after line 210's final playfield graphics fetch. Save
; main-loop pointers and camera selection: a forecast may be in progress.
c_apply_live_patch:
    lda c_live_pending
    beq c_live_irq_done
    lda c_live_color_ready
    beq c_live_irq_done
    lda coarse_x
    pha
    lda coarse_y
    pha
    lda c_bank_back
    pha
    lda c_front_back
    pha
    lda c_mat_index
    pha
    lda srcptr
    pha
    lda srcptr+1
    pha
    lda dstptr
    pha
    lda dstptr+1
    pha
    lda c_live_x
    sta coarse_x
    lda c_live_y
    sta coarse_y
    lda c_live_bank
    sta c_bank_back
    lda c_live_page
    sta c_front_back
    ldx c_live_slot
    stx c_mat_index
    jsr c_patch_matrix
    ldx c_live_slot
    lda c_world_gen
    sta c_mat_gen,x
    ; Publish cell repairs and their colors in the SAME invisible window.
    ; Main waits for this whole operation, so both costs are timed exactly.
    lda c_need_color
    beq +
    jsr c_colors_required
+
    lda #0
    sta c_live_pending
    pla
    sta dstptr+1
    pla
    sta dstptr
    pla
    sta srcptr+1
    pla
    sta srcptr
    pla
    sta c_mat_index
    pla
    sta c_front_back
    pla
    sta c_bank_back
    pla
    sta coarse_y
    pla
    sta coarse_x
c_live_irq_done:
    ; irq_hud expects A=0 when resetting its split-stage selector.
    lda #0
    rts
c_live_pending: !byte 0
c_live_slot: !byte 0
c_live_x: !byte 0
c_live_y: !byte 0
c_live_bank: !byte 2
c_live_page: !byte 0
c_live_width: !byte 0
c_live_rows: !byte 0
c_live_frame: !byte 0
c_live_color_ready: !byte 0
