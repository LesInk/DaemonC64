; Shared ACME entry point. tools/stress.py selects the playable dungeon
; with --tier dungeon --play, or a scripted benchmark for the chosen tier.
!ifndef MEASURE_FRAMES { MEASURE_FRAMES = 18000 }
!ifndef WARMUP_FRAMES { WARMUP_FRAMES = 300 }
!ifndef FORCE_OVERLOAD { FORCE_OVERLOAD = 0 }
!ifndef PAL { PAL = 0 }
!ifndef FORCE_SEAM { FORCE_SEAM = 0 }
!ifndef REPEAT_COMPOSITE { REPEAT_COMPOSITE = 0 }
!ifndef WRONG_COMPOSITE_COLOR { WRONG_COMPOSITE_COLOR = 0 }
!ifndef START_SCENARIO { START_SCENARIO = 0 }
!ifndef END_SCENARIO { END_SCENARIO = 8 }
!ifndef WALK { WALK = 0 }
!ifndef DEVELOPMENT { DEVELOPMENT = 0 }
!ifndef DUNGEON { DUNGEON = 0 }
!ifndef COMPOSITE { COMPOSITE = 0 }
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
!if WALK { !source "src/engine/zero-page.asm" }
* = $0801
!byte $0c,$08,$0a,$00,$9e,$32,$30,$36,$31,$00,$00,$00
* = $080d
    jmp boot
!source "src/engine/blockout.asm"

!if WALK {
    ; Boot and engine_reset finish before the first dungeon can be
    ; generated. Keep their one-time setup together in the world buffer.
    drum_start = *
    * = boot_setup
}
boot:
    jsr engine_init
!if WALK {
    +init_zp zp_image_02, depth, zp_size_02
    +init_zp zp_image_3f, seed, zp_size_3f
    +init_zp zp_image_61, mouse_x, zp_size_61
    jsr opening
    ; F5 has finished with the ROM. Snapshot its serial workspace before
    ; installing the live frame and gameplay variables in the same range.
    ldx #zp_size_90-1
-
    lda serial_workspace,x
    sta serial_backup,x
    lda zp_image_90,x
    sta serial_workspace,x
    dex
    bpl -
    +init_zp zp_image_c0, ai_x, zp_size_c0
    +init_zp zp_image_cd, cast_type, zp_size_cd
}
!if WALK = 0 {
    lda #START_SCENARIO
    sta scenario
!if START_SCENARIO { lda #0 }
    sta test_status
}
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
!if WALK {
    jmp test_loop
    !if * > zp_image_02 { !error "Game startup overlaps initial state" }
    * = drum_start
    !source "src/engine/battle.asm"
drum_end:
    !if * > $0e4e { !error "Drum player overlaps the frame loop" }
    * = $0e4e
}
test_loop:
    lda pending
    beq test_loop
    ; IRQ owns pending: clear only when all required work is complete.
    jsr timer_start
!if COMPOSITE & (WALK = 0) {
    ; An outstanding late publication cannot be overwritten by the next
    ; simulation step. Include this wait in timing; elapsed/missed-frame
    ; checks and the explicit late-publication counter must reject it.
c_wait_previous_publication:
    lda ready
    bne c_wait_previous_publication
}
!if WALK {
    jsr a_step                ; interactive input needs no scripted turn
} else {
    jsr engine_script
    jsr engine_step
}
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
!if COMPOSITE {
    bne +
    jmp warming
+
} else {
    beq warming
}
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
!if COMPOSITE {
    lda step_count
    sta c_peak_step
    lda step_count+1
    sta c_peak_step+1
}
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
!if WALK {
    ; Manual play has no finish line. Keep timing counters running across wrap.
    jmp finish_work
} else {
    lda measured+1
    cmp #>MEASURE_FRAMES
    bne finish_work
    lda measured
    cmp #<MEASURE_FRAMES
    bne finish_work
!if GRID { sei }
    lda #0
    sta running
!if COMPOSITE {
    ; Pixel capture must see the completed current playfield, not a mixture
    ; of this frame's upper rows and the previous frame's lower rows.
    ; Drain outside the timed interval, with raster IRQs still enabled.
    sta pending
    lda c_display_seq
    sta c_capture_seq
    cli
c_finish_publication:
    lda c_display_seq
    cmp c_capture_seq
    beq c_finish_publication
c_finish_ready:
    lda ready
    bne c_finish_ready
c_finish_display:
    lda $d011
    bmi c_display_complete
    lda $d012
    cmp #216
    bcc c_finish_display
c_display_complete:
    sei
}
    jsr save_result
scenario_checkpoint:
    inc scenario
    lda scenario
    cmp #END_SCENARIO
    beq all_done
    ; Reset outside the measured run. Raster IRQs remain disabled here.
    jmp next_scenario
}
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
!if WALK {
    lda save_request
    beq +
    jsr disk_pause
+
}
    cli
    jmp test_loop
!if WALK = 0 {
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
}

timer_start:
!if COMPOSITE & (WALK = 0) { lda c_color_seq : sta c_start_seq }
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
!if COMPOSITE & (WALK = 0) {
    lda c_color_seq
    sta c_end_seq
    lda #0
    sta c_extra_color
    lda ready
    beq c_no_extra_snapshot
    lda c_need_color
    beq c_no_extra_snapshot
    inc c_extra_color
c_no_extra_snapshot:
}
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
!if COMPOSITE & (WALK = 0) {
    lda c_color_seq
    cmp c_end_seq
    bne timer_finish
}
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
!if COMPOSITE & (WALK = 0) {
    lda c_end_seq
    cmp c_start_seq
    bne c_color_already_timed
    lda c_extra_color
    beq c_color_already_timed
    clc
    lda last_cycles
    adc #<COMPOSITE_COLOR_CYCLES
    sta last_cycles
    lda last_cycles+1
    adc #>COMPOSITE_COLOR_CYCLES
    sta last_cycles+1
    bcc +
    lda #255
    sta last_cycles
    sta last_cycles+1
+
c_color_already_timed:
}
    rts
elapsed_high: !byte 0

!if ANCHORS {
    !source "src/engine/anchors.asm"
} else {
!if SIZED {
!if COMPOSITE { * = $1600 } else { * = $2000 }
    !source "src/engine/sized.asm"
    !if * > $3800 { !error "Sized engine overlaps state" }
}

}
; The interactive PRG keeps the same live timing counters and CIA
; sampler. Only scripted runs publish eight records to a fixed address.
!if WALK = 0 {
    !if * > $3c00 { !error "Code overlaps benchmark ABI" }
}
!if GRID {
!if ANCHORS {
    !if WALK {
        * = $7000
grid_fx_pointer: !fill 8,$40
        !source "src/engine/attributes.asm"
        !source "src/engine/status.asm"
        !if * > $7400 { !error "Stats overlap SID" }
    } else {
        * = $7200
        !source "src/engine/grid-data.asm"
    }
    !if * > $7700 { !error "Anchor state overlaps palette" }
} else {
    !if * > $3800 { !error "Code overlaps character-tier state" }
    !if COMPOSITE { * = $3780 } else { * = $3800 }
    !source "src/engine/grid-data.asm"
    !if COMPOSITE { !if * > $3a00 { !error "Composite state overlaps fourth color program" } }
    !if * > $3c00 { !error "Character state overlaps benchmark ABI" }
}
}
!if WALK = 0 {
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
}

!if ANCHORS {
    !source "src/engine/anchor-assets.asm"
} else {
    !source "src/engine/assets.asm"
}
