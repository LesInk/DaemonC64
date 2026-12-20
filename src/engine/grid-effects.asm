grid_effects:
    ; Logical particles have independent coordinates and directions.
    ; Advance every particle each video frame, even when it is not one of
    ; the <=8 hardware sprites selected for display on this frame.
!if SIZED {
!if ANCHORS { lda a_play } else { lda step_count }
    and #31
    sta g_phase
}
    ldx #EFFECT_COUNT-1
g_effect_update:
    inc g_fx_ticks,x
    inc g_fx_age,x
!if SIZED {
    cpx g_phase
} else {
    lda step_count
    and #31
}
    bne +
    lda g_fx_dir,x
    clc
    adc #1
    and #7
    sta g_fx_dir,x
+
    ldy g_fx_dir,x
    lda g_fx_x,x
    clc
    adc g_efdx,y
    sta g_fx_nx
    lda g_fx_y,x
    clc
    adc g_efdy,y
    sta g_fx_ny
    cmp #24
    bcc g_effect_bounce
    cmp #121
    bcs g_effect_bounce
    lda g_fx_nx
    cmp #8
    bcc g_effect_bounce
    cmp #233
    bcs g_effect_bounce
    sta g_fx_x,x
    lda g_fx_ny
    sta g_fx_y,x
    jmp g_effect_band
g_effect_bounce:
    ; Reject the proposed point outside the effect viewport and reverse
    ; its direction. Keeping the old coordinates avoids wrapping artifacts.
    lda g_fx_dir,x
    clc
    adc #4
    and #7
    sta g_fx_dir,x
g_effect_band:
    ; Two stress scenarios deliberately force all effects into one raster
    ; band. This tests the worst overlap case instead of helpful spacing.
    lda scenario
    cmp #4
    beq +
    cmp #7
    bne g_effect_next
+
    lda #72
    sta g_fx_y,x
g_effect_next:
    dex
    bpl g_effect_update
    lda #0
    sta grid_fx_msb
    sta g_loop
    lda g_fx_cursor
    sta g_index
!if SIZED {
    tax
    ldy #0
}
g_schedule:
    ; Fair round-robin presentation: copy the next group into eight hardware
    ; slots, track their maximum invisible age, then resume from this cursor
    ; next frame. Flicker for >8 logical effects is deliberate; starvation is
    ; a test failure. World creatures/items never consume these sprite slots.
!if SIZED = 0 { ldx g_index }
    lda g_fx_age,x
    cmp g_fx_maxgap
    bcc +
    sta g_fx_maxgap
+
    lda #0
    sta g_fx_age,x
    inc g_fx_seen_lo,x
    bne +
    inc g_fx_seen_hi,x
+
!if SIZED = 0 { ldy g_loop }
    txa
    sta g_fx_ids,y
    lda g_fx_dir,x
    clc
    adc #64
    sta grid_fx_pointer,y
    lda g_fx_x,x
    clc
    adc #56
    sta actor_x,y
    bcc +
    lda grid_fx_msb
    ora bit_masks,y
    sta grid_fx_msb
+
    lda g_fx_y,x
    clc
    adc #67
    sta actor_y,y
!if SIZED {
    inx
    cpx #EFFECT_COUNT
    bcc +
    ldx #0
+
    iny
!if EFFECT_COUNT < 8 { cpy #EFFECT_COUNT } else { cpy #8 }
    bne g_schedule
    stx g_index
} else {
    inc g_index
    lda g_index
    cmp #EFFECT_COUNT
    bcc +
    lda #0
    sta g_index
+
    inc g_loop
    lda g_loop
!if EFFECT_COUNT < 8 { cmp #EFFECT_COUNT } else { cmp #8 }
    bne g_schedule
}
!if STARVE_FX = 0 {
    lda g_index
    sta g_fx_cursor
}
    rts
