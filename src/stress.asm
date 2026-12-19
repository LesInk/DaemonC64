; Separate benchmark binary. Engine is also included by blockout.asm.
!ifndef MEASURE_FRAMES { MEASURE_FRAMES = 18000 }
!ifndef WARMUP_FRAMES { WARMUP_FRAMES = 300 }
!ifndef FORCE_OVERLOAD { FORCE_OVERLOAD = 0 }
!ifndef PAL { PAL = 0 }
!ifndef FORCE_SEAM { FORCE_SEAM = 0 }
!ifndef SIZED { SIZED = 0 }
!ifndef POINT_COLLISION { POINT_COLLISION = 0 }
!ifndef FREEZE_SCROLL { FREEZE_SCROLL = 0 }
!ifndef GRID { GRID = 0 }
!ifndef GRID_CAMERA { GRID_CAMERA = 1 }
!ifndef CREATURE_COUNT { CREATURE_COUNT = 8 }
!ifndef EFFECT_COUNT { EFFECT_COUNT = 16 }
!ifndef ITEM_COUNT { ITEM_COUNT = 16 }
!ifndef STEP_PERIOD { STEP_PERIOD = 8 }
!ifndef ERASE_LOOT { ERASE_LOOT = 0 }
!ifndef STARVE_FX { STARVE_FX = 0 }
!ifndef GRID_PROFILE { GRID_PROFILE = 0 }
BENCHMARK = 1
* = $0801
!byte $0c,$08,$0a,$00,$9e,$32,$30,$36,$31,$00,$00,$00
* = $080d
    jmp boot
!source "src/engine/blockout.asm"

boot:
    jsr engine_init
    lda #0
    sta scenario
    sta test_status
next_scenario:
    jsr engine_reset
    lda #0
    sta measured
    sta measured+1
    sta warm_count
    sta warm_count+1
    sta misses
    sta misses+1
    sta late_splits
    sta late_splits+1
    sta max_cycles
    sta max_cycles+1
    sta sum_state
    sta sum_state+1
    sta max_ui_age
    sta frames_elapsed
    sta frames_elapsed+1
    sta completed
    sta completed+1
    sta measuring
    sta ready
    sta pending
    sta armed
    sta max_frame_cycles
    sta max_frame_cycles+1
    lda #$ff
    sta min_frame_cycles
    sta min_frame_cycles+1
    lda #1
    sta running
    cli
test_loop:
    lda pending
    beq test_loop
    ; IRQ owns pending: clear only when all required work is complete.
    jsr timer_start
    jsr engine_script
    jsr engine_step
!if FORCE_OVERLOAD {
    ; Deliberately exceed a frame, validating the external failure gate.
!if FORCE_OVERLOAD = 2 {
    ldx #64
} else {
    ldx #24
}
overload_outer:
    ldy #0
overload_inner:
    dey
    bne overload_inner
    dex
    bne overload_outer
}
    jsr timer_finish
!if GRID = 0 {
    sei
}
    lda measuring
    beq warming
    inc completed
    bne +
    inc completed+1
+
    lda last_cycles+1
    cmp max_cycles+1
    bcc cycle_recorded
    bne new_max
    lda last_cycles
    cmp max_cycles
    bcc cycle_recorded
new_max:
!if SIZED & GRID_PROFILE {
    ldx #9
s_peak_copy:
    lda g_stamps,x
    sta s_peak_stamps,x
    dex
    bpl s_peak_copy
    lda step_count
    sta s_peak_step
}
    lda last_cycles
    sta max_cycles
    lda last_cycles+1
    sta max_cycles+1
cycle_recorded:
    inc measured
    bne +
    inc measured+1
+
    lda measured+1
    cmp #>MEASURE_FRAMES
    bne finish_work
    lda measured
    cmp #<MEASURE_FRAMES
    bne finish_work
!if GRID { sei }
    lda #0
    sta running
    jsr save_result
scenario_checkpoint:
    inc scenario
    lda scenario
    cmp #8
    beq all_done
    ; Reset outside the measured run. Raster IRQs remain disabled here.
    jmp next_scenario
warming:
    inc warm_count
    bne +
    inc warm_count+1
+
    lda warm_count+1
    cmp #>WARMUP_FRAMES
    bne finish_work
    lda warm_count
    cmp #<WARMUP_FRAMES
    bne finish_work
    lda #0
    sta frames_elapsed
    sta frames_elapsed+1
    sta sum_state
    sta sum_state+1
    sta max_ui_age
    lda #1
    sta measuring
finish_work:
!if GRID = 0 {
    lda #1
    sta ready
}
    lda #0
    sta pending
    cli
    jmp test_loop
all_done:
    lda #2
    sta test_status
    lda #0
    sta pending
    cli
benchmark_done:
    jmp benchmark_done

save_result:
    lda scenario
    asl
    asl
    asl
    asl
    asl
    tax
    ldy #0
copy_result:
    lda measured,y
    sta results,x
    inx
    iny
    cpy #32
    bne copy_result
    rts

timer_start:
    ; Cascaded CIA2 A/B give a 32-bit elapsed clock, including DMA/IRQs.
    lda $dd07
    sta start_timer+3
    lda $dd06
    sta start_timer+2
    lda $dd05
    sta start_timer+1
    lda $dd04
    sta start_timer
    lda $dd05
    cmp start_timer+1
    bne timer_start
    lda $dd06
    cmp start_timer+2
    bne timer_start
    lda $dd07
    cmp start_timer+3
    bne timer_start
    rts
timer_finish:
    lda $dd07
    sta end_timer+3
    lda $dd06
    sta end_timer+2
    lda $dd05
    sta end_timer+1
    lda $dd04
    sta end_timer
    lda $dd05
    cmp end_timer+1
    bne timer_finish
    lda $dd06
    cmp end_timer+2
    bne timer_finish
    lda $dd07
    cmp end_timer+3
    bne timer_finish
    sec
    lda start_timer
    sbc end_timer
    sta last_cycles
    lda start_timer+1
    sbc end_timer+1
    sta last_cycles+1
    lda start_timer+2
    sbc end_timer+2
    sta elapsed_high
    lda start_timer+3
    sbc end_timer+3
    ora elapsed_high
    beq +
    ; Saturate the reported maximum; long stalls must never wrap to PASS.
    lda #$ff
    sta last_cycles
    sta last_cycles+1
+
    rts
elapsed_high: !byte 0

!if SIZED {
    * = $2000
    !source "src/engine/sized.asm"
    !if * > $3800 { !error "Sized engine overlaps state" }
}

; Machine-readable ABI v1: 32-byte header, eight 32-byte records.
!if * > $3c00 { !error "Code overlaps benchmark ABI" }
!if GRID {
    !if * > $3800 { !error "Code overlaps character-tier state" }
    * = $3800
    !source "src/engine/grid-data.asm"
    !if * > $3c00 { !error "Character state overlaps benchmark ABI" }
}
* = $3c00
stats:
!text "D64B"
!byte 1, PAL, FORCE_OVERLOAD, FORCE_SEAM
!word MEASURE_FRAMES, WARMUP_FRAMES
test_status: !byte 0
scenario: !byte 0
!byte GRID
!fill 17,0
results:
!fill 8*32,0

!source "src/engine/assets.asm"
