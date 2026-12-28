!ifndef WALK { WALK = 0 }
!ifndef ANCHORS { ANCHORS = 0 }
; Shared block-out engine. BENCHMARK controls scripted inputs/diagnostic code.
; VIC bank $4000: HUD matrix $4000, screen A $4400, font A $4800,
; sprites $5000, screen B $5400, font B $5800, bitmap $6000.
; World: 64x64 16px tiles at $c000, expanded char-pair cache $8000-$bfff.
; WALK leaves a blank raster gap below the status line. It consumes
; no matrix row, leaving room for the incoming bottom half-cell.
FIELD_ROW = 2-WALK
HUD_SCREEN = $4000+(FIELD_ROW+18)*40
HUD_BITMAP = $6000+(FIELD_ROW+18)*320
srcptr = $f7
dstptr = $f9
map_a = $fb
map_b = $fd
!macro grid_stamp .offset {
.again:
    lda $dd05
    sta g_stamps+.offset+1
    lda $dd04
    sta g_stamps+.offset
    lda $dd05
    cmp g_stamps+.offset+1
    bne .again
}

engine_init:
    sei
    lda #$7f
    sta $dc0d
    sta $dd0d
    lda $dc0d
    lda $dd0d
    lda #0
    sta $d01a
    sta $d015
    sta $d020
    sta $d021
    sta $dc02
    sta $dc03
    lda #$33
    sta $01
    ldx #0
copy_font:
!for page,0,7 {
!if COMPOSITE {
!if page < 2 {
    lda $d000+page*256,x
    !if WALK { sta $4800+page*256,x } else { sta $7000+page*256,x }
}
} else {
!if (SIZED = 0) | (page < 4) {
    lda $d000+page*256,x
    sta $4800+page*256,x
!if SIZED = 0 { sta $5800+page*256,x }
}
}
}
    inx
    bne copy_font
    lda #$35
    sta $01
!if WALK {
    ; Header and playfield share the same alphabet.
    ldx #7
    lda #0
    sta $7fff             ; VIC idle fetch during the header gap
-
    sta $4800,x
    dex
    bpl -
}
    lda $dd02
    ora #3
    sta $dd02
    lda $dd00
    and #$fc
    ora #2
    sta $dd00
    lda #<irq
    sta $fffe
    lda #>irq
    sta $ffff
    lda #<nmi
    sta $fffa
    lda #>nmi
    sta $fffb
    lda #$1b
    sta $d011
    lda #8
    sta $d016
    lda #$12
    sta $d018
    lda #0
    sta $d010
    sta $d017
    sta $d01b
    sta $d01c
    sta $d01d
    ldx #0
clear_screens:
!if COMPOSITE { lda #0 } else { lda #32 }
!if WALK {
!for page,0,2 { sta $4400+page*256,x }
    sta $4620,x
} else {
!for page,0,3 {
    sta $4400+page*256,x
!if SIZED = 0 { sta $5400+page*256,x }
}
}
    lda #12
!for page,0,3 { sta $d800+page*256,x }
    lda #$b0
!if WALK = 0 { !for page,0,3 { sta $4000+page*256,x } }
    inx
    bne clear_screens
    ldx #39
hud_colors:
    lda #$b0
    cpx #7
    bcs +
    lda #$20
+
    cpx #27
    bcc +
    lda #$60
+
!if WALK { cpx #33 } else { cpx #34 }
    bcc +
    lda #$50
+
!for row,0,4 { sta HUD_SCREEN+row*40,x }
    dex
    bpl hud_colors
    ldx #7
sprite_setup:
    txa
    clc
    adc #$40
    sta $47f8,x
!if SIZED = 0 { sta $57f8,x }
    lda actor_colors,x
    sta $d027,x
    dex
    bpl sprite_setup
    ldx #39
top_labels:
    lda title,x
    sta $4400,x
!if SIZED = 0 { sta $5400,x }
!if WALK = 0 {
    lda subtitle,x
    sta $4428,x
}
!if SIZED = 0 { sta $5428,x }
    dex
    bpl top_labels
!if GRID { jsr grid_init }
!if COMPOSITE = 0 {
    ldx #0
backup_hud:
!for page,0,6 {
    lda $7900+page*256,x
    sta $6000+page*256,x
}
    inx
    bne backup_hud
}
!if SIZED = 0 { jsr create_world }
    lda #$ff
    sta $dd04
    sta $dd05
    sta $dd06
    sta $dd07
    lda #$11
    sta $dd0e
    lda #$51
    sta $dd0f
!if WALK = 0 {
    lda #8
    sta $d418
    lda #$20
    sta $d401
    lda #$21
    sta $d404
    lda #0
    sta $d405
    lda #$80
    sta $d406
    ldx #0
guard_init:
    lda #$a5
    sta $3f00,x
    sta $7800,x
    inx
    bne guard_init
}
    rts

!if WALK {
    ; The playable game calls engine_reset only once. Run it in the
    ; future world buffer, leaving its old space for the battle melody.
    ; The save validator at $0810 and the IRQ below keep their addresses.
battle_lead:
    !binary "src/art/finale.siddata",71
battle_lead_end:
    !if * > $0971 { !error "Battle melody overlaps the frame loop" }
    * = $8600
}
engine_reset:
!if COMPOSITE {
    jsr c_restore_compressed_hud
c_hud_restored_checkpoint:
} else {
    ldx #0
restore_hud:
!for page,0,6 {
    lda $6000+page*256,x
    sta $7900+page*256,x
}
    inx
    bne restore_hud
}
    ldx #24
reset_skill_colors:
    lda #$b0
    sta HUD_SCREEN+1*40,x
    sta HUD_SCREEN+2*40,x
    sta HUD_SCREEN+3*40,x
    sta HUD_SCREEN+4*40,x
    dex
    cpx #6
    bne reset_skill_colors
    lda #0
!if WALK = 0 { sta front }
    sta fine_front
    sta step_count
    sta step_count+1
!if WALK = 0 {
    sta hud_updates
    sta hud_updates+1
}
    sta collisions
    sta collisions+1
!if WALK = 0 {
    sta world_origin_x
    sta world_origin_y
}
    sta split_stage
!if WALK = 0 {
    sta ui_dirty
    sta ui_cursor
    sta render_count
    sta render_count+1
    sta map_previous+1
    sta tick_valid
    lda #$ff
    sta selected_skill
    lda #64
    sta camera_x
    lda #128
    sta camera_y
    ldx #7
reset_actors:
    lda actor_start_x,x
    sta actor_x,x
    lda actor_start_y,x
    sta actor_y,x
    lda #1
    sta actor_vx,x
    sta actor_vy,x
    lda #0
    sta ui_age,x
    dex
    bpl reset_actors
}
!if GRID { jsr grid_reset }
!if COMPOSITE { lda #36 } else { lda #40 }
    sta $d012
    sta irq_lines
    lda #$1b
    sta $d011
    lda #1
    sta $d019
    sta $d01a
    rts

!if WALK {
    boot_setup = *
    * = $0971
}
; Deterministic inputs belong to the harness, not to the engine.
!if BENCHMARK {
engine_script:
!if WALK = 0 {
!if GRID {
!if SIZED {
!if ANCHORS { rts }
    lda scenario
    cmp #6
    bcc sized_camera_done
    lda step_count
    and #64
    bne sized_camera_left
    inc camera_x
    jmp sized_camera_y
sized_camera_left:
    dec camera_x
sized_camera_y:
    lda scenario
    cmp #7
    bne sized_camera_done
    lda step_count
    asl
    eor step_count
    and #128
    bne sized_camera_up
    inc camera_y
    rts
sized_camera_up:
    dec camera_y
sized_camera_done:
} else {
!if GRID_CAMERA {
    lda scenario
    cmp #6
    bcc grid_camera_done
    lda step_count
    and #(STEP_PERIOD-1)
    bne grid_camera_done
    lda step_count
    and #64
    bne grid_camera_left
    lda camera_x
    clc
    adc #8
    sta camera_x
    jmp grid_camera_y
grid_camera_left:
    lda camera_x
    sec
    sbc #8
    sta camera_x
grid_camera_y:
    lda scenario
    cmp #7
    bne grid_camera_done
    lda step_count
    asl
    eor step_count
    and #128
    bne grid_camera_up
    lda camera_y
    clc
    adc #8
    sta camera_y
    rts
grid_camera_up:
    lda camera_y
    sec
    sbc #8
    sta camera_y
grid_camera_done:
}
}
    rts
}
    lda #1
    sta camera_speed
    lda scenario
    cmp #6
    bcc +
    inc camera_speed
+
    lda scenario
    cmp #1
    bne script_scroll
    lda step_count+1
    and #3
    asl
    asl
    asl
    asl
    sta world_origin_x
    lda step_count+1
    lsr
    lsr
    and #3
    asl
    asl
    asl
    asl
    sta world_origin_y
    rts
script_scroll:
    cmp #2
    beq script_x
    cmp #4
    beq script_x
    cmp #6
    bcs script_x
    jmp script_y
script_x:
    lda step_count
    and #64
    bne script_left
    lda camera_x
    clc
    adc camera_speed
    sta camera_x
    jmp script_y
script_left:
    lda camera_x
    sec
    sbc camera_speed
    sta camera_x
script_y:
    lda scenario
    cmp #3
    beq script_move_y
    cmp #4
    beq script_move_y
    cmp #6
    bcs script_move_y
    rts
script_move_y:
    lda step_count
    asl
    eor step_count
    and #128
    bne script_up
    lda camera_y
    clc
    adc camera_speed
    sta camera_y
    rts
script_up:
    lda camera_y
    sec
    sbc camera_speed
    sta camera_y
    rts
}

}
engine_step:
!if ANCHORS {
    !if WALK = 0 { jmp a_step }
} else {
    inc step_count
    bne +
    inc step_count+1
+
    lda camera_x
    lsr
    lsr
    lsr
    clc
    adc world_origin_x
    sta coarse_x
    lda camera_y
    lsr
    lsr
    lsr
    clc
    adc world_origin_y
    sta coarse_y
    lda camera_x
    and #7
    eor #7
    sta fine_back
    lda camera_y
    and #7
    sta glyph_phase
!if GRID {
!if SIZED = 0 {
    lda #0
    sta fine_back
    sta glyph_phase
}
!if GRID_PROFILE { +grid_stamp 0 }
!if COMPOSITE { lda #0 : sta c_defer_colors : sta c_frame_builds : sta c_stage_used : sta c_live_frame : sta c_rows_copied }
    jsr grid_move
!if GRID_PROFILE { +grid_stamp 2 }
    jsr grid_effects
!if GRID_PROFILE { +grid_stamp 4 }
    jsr grid_loot_tick
    jsr grid_service
!if GRID_PROFILE { +grid_stamp 6 }
} else {
    jsr actors_step
    jsr render_view
    jsr render_glyphs
}
!if COMPOSITE {
    lda step_count
    and #7
    cmp #2
    bne c_ui_idle
}
    jsr hud_step
!if SIZED {
    lda step_count
    and #7
!if COMPOSITE { cmp #2 } else {
    cmp #3
}
    bne +
    jsr skill_step
+
} else { jsr skill_step }
    jsr top_step
!if COMPOSITE { c_ui_idle: }
!if GRID_PROFILE { +grid_stamp 8 }
    ; A tiny SID tone models a real register update, not a future music driver.
    lda step_count
    sta $d400
!if BENCHMARK {
    lda measuring
    beq +
    clc
    lda sum_state
    adc camera_x
    sta sum_state
    lda sum_state+1
    adc #0
    sta sum_state+1
    clc
    lda sum_state
    adc camera_y
    sta sum_state
    lda sum_state+1
    adc #0
    sta sum_state+1
    clc
    lda sum_state
    adc step_count
    sta sum_state
    lda sum_state+1
    adc #0
    sta sum_state+1
+
}
    rts

}
!if COMPOSITE = 0 {
render_view:
    lda #0
    sta row_index
render_row:
    lda coarse_y
    clc
    adc row_index
    and #127
    tax
    lda cache_lo,x
    clc
    adc coarse_x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    ldx row_index
    lda screen_lo,x
    sta dstptr
    lda front
    eor #1
    asl
    asl
    asl
    asl
    clc
    adc screen_hi,x
    sta dstptr+1
    ldy #0
    ; Unroll columns: 13 cycles/cell, no per-cell loop overhead.
!for col,0,31 {
    lda (srcptr),y
    sta (dstptr),y
    iny
}
    inc row_index
    lda row_index
    cmp #18
    beq +
    jmp render_row
+
    inc render_count
    bne +
    inc render_count+1
+
    rts

; Vertical sub-character motion is generated in four pair glyphs rather
; than changing D011 mid-display. This keeps both text/bitmap splits fixed.
; This block-out uses two terrain patterns; richer tiles need a new budget.
!if COMPOSITE = 0 {
render_glyphs:
    lda #0
    sta dstptr
    lda front
    eor #1
    asl
    asl
    asl
    asl
    clc
    adc #$4c
    sta dstptr+1
    lda glyph_phase
    asl
    asl
    asl
    asl
    asl
    tax
    ldy #0
!for glyph_byte,0,31 {
    lda glyph_table+glyph_byte,x
    sta (dstptr),y
    iny
}
    rts

}
actors_step:
    ldx #7
actor_next:
    stx actor_index
    lda actor_x,x
    clc
    adc actor_vx,x
    cmp #57
    bcc actor_turn
    cmp #248
    bcs actor_turn
    sta proposed_x
    sec
    sbc #56
    lsr
    lsr
    lsr
    clc
    adc coarse_x
    sta probe_x
    lda actor_y,x
    sec
    sbc #67
    lsr
    lsr
    lsr
    clc
    adc coarse_y
    and #127
    tay
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    ldy probe_x
    lda (srcptr),y
    and #2
    bne actor_hit
    lda proposed_x
    sta actor_x,x
    jmp actor_vertical
actor_hit:
    inc collisions
    bne actor_turn
    inc collisions+1
actor_turn:
    lda actor_vx,x
    eor #$ff
    clc
    adc #1
    sta actor_vx,x
actor_vertical:
    lda actor_y,x
    clc
    adc actor_vy,x
    cmp #104
    bcc actor_y_turn
    cmp #184
    bcs actor_y_turn
    sta actor_y,x
    jmp actor_finish
actor_y_turn:
    lda actor_vy,x
    eor #$ff
    clc
    adc #1
    sta actor_vy,x
actor_finish:
!if BENCHMARK {
    lda scenario
    cmp #5
    bcc +
    lda #144
    sta actor_y,x
+
}
    ldx actor_index
    dex
    bmi actors_done
    jmp actor_next
actors_done:
    rts

}
!if WALK = 0 {
hud_step:
!if COMPOSITE { lda #255 : sta ui_dirty }
    lda step_count
    and #7
    bne hud_pressure
    lda #$ff
    sta ui_dirty
hud_pressure:
!if BENCHMARK {
    lda scenario
    cmp #6
    bcc +
    lda #$ff
    sta ui_dirty
+
}
    ldx #7
age_items:
    lda ui_dirty
    and bit_masks,x
    beq next_age
    inc ui_age,x
    lda ui_age,x
    cmp max_ui_age
    bcc next_age
    sta max_ui_age
next_age:
    dex
    bpl age_items
    ldx ui_cursor
    lda ui_dirty
    and bit_masks,x
    beq hud_advance
    lda #0
    sta ui_age,x
    lda bit_masks,x
    eor #$ff
    and ui_dirty
    sta ui_dirty
    lda hud_lo,x
    sta dstptr
    lda hud_hi,x
    sta dstptr+1
    lda step_count
    and #7
    tax
    lda fill_masks,x
    ldy #7
hud_paint:
    sta (dstptr),y
    dey
    bpl hud_paint
    inc hud_updates
    bne hud_advance
    inc hud_updates+1
hud_advance:
    inc ui_cursor
    lda ui_cursor
    and #7
    sta ui_cursor
!if SIZED { cmp #3 : bne + } else { bne + }
    jsr minimap_step
+
    rts

}
!if WALK = 0 {
skill_step:
    lda step_count
    lsr
    lsr
    lsr
    lsr
    lsr
    cmp #6
    bcc +
    lda #0
+
    cmp selected_skill
    beq skill_done
    sta next_skill
    ldx selected_skill
    bmi first_selection
    lda #$b0
    jsr skill_color
first_selection:
    ldx next_skill
    lda #$70
    jsr skill_color
    lda next_skill
    sta selected_skill
skill_done:
    rts
skill_color:
    sta paint_color
    txa
    asl
    stx color_offset
    clc
    adc color_offset
    adc #7
    tax
    ldy #2
skill_cell:
    lda paint_color
    sta HUD_SCREEN+1*40,x
    sta HUD_SCREEN+2*40,x
    sta HUD_SCREEN+3*40,x
    sta HUD_SCREEN+4*40,x
    inx
    dey
    bpl skill_cell
    rts
}

!if WALK = 0 {
minimap_step:
    lda map_previous+1
    beq first_map_marker
    sta dstptr+1
!if COMPOSITE = 0 {
    sec
    sbc #$19
    sta srcptr+1
}
    lda map_previous
    sta dstptr
!if COMPOSITE = 0 {
    sta srcptr
}
    ldy #0
!if COMPOSITE {
    ; Keep the overwritten bitmap byte, since the HUD is stored compressed.
    lda c_map_static
} else {
    lda (srcptr),y
}
    sta (dstptr),y
first_map_marker:
    ; Four cells per minimap pixel. Track the knight in walk mode and
    ; the camera center during the scripted benchmarks.
!if WALK {
    lda a_x
    clc
    adc #1
    lsr
    lsr
    sta map_pixel_x
    lda a_y
    clc
    adc #1
} else {
    lda coarse_x
    clc
    adc #16
    lsr
    lsr
    sta map_pixel_x
    lda coarse_y
    clc
    adc #9
}
    lsr
    lsr
    clc
    adc #4
    tay
    lda map_pixel_x
    and #$f8
    clc
    adc #16 ; column 34*8 = 272: low byte 16, high byte +1
    adc bitmap_row_lo,y
    sta dstptr
    sta map_previous
    lda bitmap_row_hi,y
    adc #1
    sta dstptr+1
    sta map_previous+1
    lda map_pixel_x
    and #7
    tax
    lda pixel_bits,x
    ldy #0
!if COMPOSITE {
    pha
    lda (dstptr),y
    sta c_map_static
    pla
}
    eor (dstptr),y
    sta (dstptr),y
    rts

top_step:
    lda step_count
    and #15
    tax
    lda hex_digits,x
    sta $4425
!if SIZED = 0 { sta $5425 }
    lda step_count
    lsr
    lsr
    lsr
    lsr
    tax
    lda hex_digits,x
    sta $4424
!if SIZED = 0 { sta $5424 }
!if BENCHMARK {
    lda scenario
    clc
!if ANCHORS { lda a_anchor }
!if DUNGEON = 0 {
!if SIZED & (COMPOSITE = 0) { adc #212 } else { adc #48 }
    sta $4431
}
!if SIZED = 0 { sta $5431 }
}
    rts

}
irq:
!if WALK { cld }
    pha
    txa
    pha
    tya
    pha
!if WALK {
    lda $01
    pha
    ora #1
    sta $01
}
    lda $d012
    sec
    sbc irq_lines ; modified below to expected line each stage
    cmp #1
    bcc irq_on_time
!if BENCHMARK {
    lda measuring
    beq irq_on_time
    inc late_splits
    bne irq_on_time
    inc late_splits+1
}
irq_on_time:
    lda split_stage
    beq irq_top
    cmp #1
    beq irq_middle
    jmp irq_hud
irq_top:
    lda #$1b
    sta $d011
    lda #8
    sta $d016
!if COMPOSITE & (WALK = 0) { lda #$1c } else { lda #$12 }
    sta $d018
!if SIZED { lda #2 : sta $dd00 }
!if COMPOSITE & (WALK = 0) {
    ; The benchmark charges a conservative generated color-program bound
    ; when this IRQ has not already interrupted the timed main-loop work.
    jsr c_apply_colors
c_color_irq_done:
    inc c_color_seq
}
!if WALK {
    ; Sprite zero stays live across both raster splits. Latch the entire
    ; nine-bit X position here, before even a top-edge cursor starts DMA.
    jsr mouse_publish
} else {
    lda #0
    sta $d015
}
    lda #1
    sta split_stage
!if WALK {
    lda #57
} else {
    !if COMPOSITE { lda #60 } else { lda #64 }
}
    jmp irq_schedule
irq_middle:
!if WALK {
    ; Status text fetched at 51 ends on 58. Skip badline 59.
    ; At 63 a half-step fetches row 1 early. Hide its first four
    ; scanlines using invalid bitmap mode, keeping sprite zero live.
    lda #$1f
    sta $d011
    lda #60
-
    cmp $d012
    bne -
    ldx s_phase_back
    lda walk_blank,x
    sta $d011
    stx s_phase_front
    lda a_fonts,x
    sta $d018
    lda fine_back
    sta fine_front
    ora #8
    sta $d016
    ; Use the blank interval for all seven projectile slots. Their
    ; graphics finish above the bitmap split. Sprite zero is the mouse.
!for i,1,7 {
    lda shot_color+i
    sta $d027+i
    lda actor_x+i
    sta $d000+2*i
    lda actor_y+i
    sta $d001+2*i
    lda grid_fx_pointer+i
    sta $47f8+i
}
    lda grid_fx_enable
    ora #1
    sta $d015
    lda grid_fx_msb
    and #$fe
    ora mouse_msb
    sta $d010
    ; Leave blanking after the last header fetch on line 66 and
    ; before the aligned badline at 67. X still holds the Y mode.
    lda #66
wait_playfield:
    cmp $d012
    bne wait_playfield
!for delay,0,21 { nop }
    lda walk_y,x
    sta $d011
} else {
!if COMPOSITE { lda #0 : sta c_hold_display }
    lda ready
    beq no_swap
!if COMPOSITE {
    ; Top-border color work must precede the matrix swap. A ready flag
    ; written after that interrupt waits for the next complete publication.
    lda c_need_color
    beq +
    inc c_hold_display
    lda measuring
    beq c_late_color_recorded
    inc c_late_publications
    bne c_late_color_recorded
    inc c_late_publications+1
c_late_color_recorded:
    jmp no_swap
+
}
!if COMPOSITE { lda c_front_back } else { lda front : eor #1 }
    sta front
    lda fine_back
    sta fine_front
!if GRID {
    lda g_build_turn
    sta g_front_turn
    lda g_build_turn+1
    sta g_front_turn+1
    lda g_build_cx
    sta g_front_cx
    lda g_build_cy
    sta g_front_cy
!if SIZED {
    lda g_build_step
    sta g_front_step
    lda g_build_step+1
    sta g_front_step+1
}
}
    lda #0
    sta ready
no_swap:
!if SIZED {
!if COMPOSITE {
    lda c_hold_display
    bne c_keep_display_phase
}
    lda fine_back
    sta fine_front
    lda s_phase_back
    sta s_phase_front
!if COMPOSITE {
    lda c_bank_back
    sta c_bank_front
c_keep_display_phase:
!if ANCHORS {
    ; All four scroll fonts and both fixed bands share VIC bank 1.
    ldx s_phase_front
    lda a_fonts,x
} else {
    lda s_phase_front
    cmp #4
    bcs +
    clc
    adc #2
+
    sta c_page
    lda front
    asl
    asl
    asl
    asl
    ora c_page
}
} else {
    lda front
    asl
    asl
    asl
    asl
    asl
    ora s_phase_front
}
    sta s_vic_back
} else {
    lda front
    beq page_a
    lda #$56
    bne page_selected
page_a:
    lda #$12
page_selected:
    sta $d018
}
    ; Font/screen pointers can change early: both buffers have identical
    ; top text. Set fine X on the blank final scanline of the uppercase
    ; header, BEFORE line 67's badline stalls the CPU and fetches tiles.
!if FORCE_SEAM {
    lda #67 ; negative control: too late on the badline
} else {
    lda #66
}
wait_playfield:
    cmp $d012
    bne wait_playfield
!if COMPOSITE {
    lda fine_front
    ora #8
    sta $d016
    ; Switch after the final header graphics fetch, before the next badline.
!for delay,0,15 { nop }
    lda c_bank_front
    sta $dd00
    lda s_vic_back
    sta $d018
} else {
!if SIZED {
    lda #0
    sta $dd00
    lda s_vic_back
    sta $d018
}
    lda fine_front
    ora #8
    sta $d016
}
}
!if BENCHMARK { jsr tick_clock }
!if GRID & (WALK = 0) { jsr grid_publication }
!if WALK = 0 {
!if GRID {
    lda grid_fx_enable
} else {
    lda #$ff
}
    sta $d015
!if GRID {
    lda grid_fx_msb
    sta $d010
}
    ldx #7
write_sprites:
    txa
    asl
    tay
    lda actor_x,x
    sta $d000,y
    lda actor_y,x
    sta $d001,y
!if GRID {
    lda grid_fx_pointer,x
!if SIZED {
    sec
    sbc #64
    tay
!if COMPOSITE {
    lda c_ptr_bank1,y
    sta $43f8,x
    sta $47f8,x
!if ANCHORS = 0 {
    lda c_ptr_bank3,y
    sta $c3f8,x
    sta $c7f8,x
}
} else {
    lda s_sprite_ptrs,y
    sta $c3f8,x
    sta $cbf8,x
}
} else {
    sta $47f8,x
    sta $57f8,x
}
}
    dex
    bpl write_sprites
}
    lda running
    beq middle_done
!if BENCHMARK {
    lda measuring
    beq not_measuring_irq
    inc frames_elapsed
    bne +
    inc frames_elapsed+1
+
    lda pending
    beq not_measuring_irq
!if COMPOSITE {
c_missed_frame_checkpoint:
}
    inc misses
    bne not_measuring_irq
    inc misses+1
not_measuring_irq:
}
    lda #1
    sta pending
middle_done:
!if COMPOSITE & (WALK = 0) { inc c_display_seq }
    lda #2
    sta split_stage
!if COMPOSITE { lda #208 } else { lda #210 }
    jmp irq_schedule
irq_hud:
!if COMPOSITE {
    lda #210
c_wait_hud:
    cmp $d012
    bne c_wait_hud
!for delay,0,21 { nop }
}
!if SIZED { lda #2 : sta $dd00 }
    lda #$3b
    sta $d011
    lda #$08
    sta $d018
    sta $d016
!if WALK {
    jsr map_sprites
    lda #0                  ; next interrupt is the top of the screen
} else {
    lda #0
    sta $d015
}
!if COMPOSITE & (WALK = 0) { jsr c_apply_live_patch }
    sta split_stage
!if COMPOSITE { lda #36 } else { lda #40 }
irq_schedule:
    sta $d012
    sta irq_lines
    lda #1
    sta $d019
!if WALK {
    pla
    sta $01
}
    pla
    tay
    pla
    tax
    pla
    rti
nmi:
    rti

!if BENCHMARK {
tick_clock:
    lda $dd05
    sta tick_now+1
    lda $dd04
    sta tick_now
    lda $dd05
    cmp tick_now+1
    bne tick_clock
    lda tick_valid
    beq first_tick
    lda measuring
    beq first_tick
    sec
    lda tick_previous
    sbc tick_now
    sta tick_interval
    lda tick_previous+1
    sbc tick_now+1
    sta tick_interval+1
    cmp min_frame_cycles+1
    bcc new_min_tick
    bne check_max_tick
    lda tick_interval
    cmp min_frame_cycles
    bcs check_max_tick
new_min_tick:
    lda tick_interval
    sta min_frame_cycles
    lda tick_interval+1
    sta min_frame_cycles+1
check_max_tick:
    lda tick_interval+1
    cmp max_frame_cycles+1
    bcc first_tick
    bne new_max_tick
    lda tick_interval
    cmp max_frame_cycles
    bcc first_tick
new_max_tick:
    lda tick_interval
    sta max_frame_cycles
    lda tick_interval+1
    sta max_frame_cycles+1
first_tick:
    lda tick_now
    sta tick_previous
    lda tick_now+1
    sta tick_previous+1
    lda #1
    sta tick_valid
    rts
}

!if WALK = 0 {
create_world:
    ; 64x64 logical tiles. Rooms are eight tiles wide, with door gaps.
    lda #0
    sta world_y
    sta dstptr
    lda #$c0
    sta dstptr+1
world_tile_row:
    ldy #0
world_tile:
    lda #0
    sta tile_value
    tya
    and #7
    bne check_y_wall
    lda world_y
    and #7
    cmp #4
    beq check_y_wall
    cmp #5
    beq check_y_wall
    inc tile_value
check_y_wall:
    lda world_y
    and #7
    bne store_tile
    tya
    and #7
    cmp #4
    beq store_tile
    cmp #5
    beq store_tile
    lda #1
    sta tile_value
store_tile:
    lda tile_value
    sta (dstptr),y
    iny
    cpy #64
    bne world_tile
    clc
    lda dstptr
    adc #64
    sta dstptr
    bcc +
    inc dstptr+1
+
    inc world_y
    lda world_y
    cmp #64
    bne world_tile_row
    lda #0
    sta world_y
cache_row:
    lda world_y
    lsr
    tax
    lda tile_lo,x
    sta map_a
    lda tile_hi,x
    sta map_a+1
    lda world_y
    clc
    adc #1
    and #127
    lsr
    tax
    lda tile_lo,x
    sta map_b
    lda tile_hi,x
    sta map_b+1
    ldx world_y
    lda cache_lo,x
    sta dstptr
    lda cache_hi,x
    sta dstptr+1
    lda #0
    sta world_x
cache_cell:
    lda world_x
    lsr
    tay
    lda (map_a),y
    asl
    sta tile_value
    lda (map_b),y
    ora tile_value
    ora #$80
    ldy world_x
    sta (dstptr),y
    inc world_x
    lda world_x
    cmp #128
    bne cache_cell
    inc world_y
    lda world_y
    cmp #128
    bne cache_row
    rts

; First 32 bytes are saved verbatim in each benchmark record.
}
measured: !word 0
misses: !word 0
late_splits: !word 0
max_cycles: !word 0
sum_state: !word 0
max_ui_age: !byte 0
frames_elapsed: !word 0
completed: !word 0
!if WALK = 0 {
camera_x: !byte 64
camera_y: !byte 128
front: !byte 0
step_count: !word 0
hud_updates: !word 0
collisions: !word 0
}
min_frame_cycles: !word $ffff
max_frame_cycles: !word 0
!if WALK {
; Gameplay publishes one render per step. Keep both monitor names
; for that counter. The scripted benchmarks have a separate record.
render_count = step_count
} else {
render_count: !word 0
!word 0

; The playable build puts these in the interrupt workspace in zero page.
tick_valid: !byte 0
tick_now: !word 0
tick_previous: !word 0
tick_interval: !word 0
pending: !byte 0
}
ready: !byte 0
running: !byte 0
armed: !byte 0
!if WALK = 0 { measuring: !byte 0 }
warm_count: !word 0
last_cycles: !word 0
!if WALK = 0 { start_timer: !fill 4,0 }
end_timer: !fill 4,0
split_stage: !byte 0
irq_lines: !byte 40
fine_front: !byte 0
fine_back: !byte 0
!if WALK = 0 {
coarse_x: !byte 0
coarse_y: !byte 0
camera_speed: !byte 1
world_origin_x: !byte 0
world_origin_y: !byte 0
row_index: !byte 0
glyph_phase: !byte 0
glyph_pair: !byte 0
glyph_row: !byte 0
pattern_row: !byte 0
actor_index: !byte 0
proposed_x: !byte 0
probe_x: !byte 0
ui_dirty: !byte 0
ui_cursor: !byte 0
ui_age: !fill 8,0
selected_skill: !byte $ff
next_skill: !byte 0
paint_color: !byte 0
color_offset: !byte 0
map_previous: !word 0
map_pixel_x: !byte 0
world_y: !byte 0
world_x: !byte 0
tile_value: !byte 0
actor_x: !fill 8,0
actor_y: !fill 8,0
actor_vx: !fill 8,1
actor_vy: !fill 8,1
actor_start_x: !byte 100,75,125,150,175,200,225,245
actor_start_y: !byte 130,110,120,140,150,160,170,180
}
actor_colors: !byte 1,2,5,7,8,3,3,3
bit_masks: !byte 1,2,4,8,16,32,64,128
!if WALK = 0 {
fill_masks: !byte 0,128,192,224,240,248,252,255
terrain_patterns: !byte 0,0,16,0,0,0,0,0,255,129,129,129,255,24,24,24
hex_digits:
!if SIZED & (COMPOSITE = 0) { !binary "build/stress/assets/header-hex.bin" } else { !scr "0123456789abcdef" }
}
!if ANCHORS {
!if DUNGEON {
!if WALK {
title: !scr "wasd move   1-6 pick   power            "
} else {
title: !scr "full dungeon   255 monsters   tick      "
subtitle: !scr "room   001    size 1x1    64x64 dungeon "
}
} else {
title: !scr "anchor test    100 monsters   tick      "
subtitle: !scr "camera   0    64x64 dungeon             "
}
} else {
title: !scr "daemonc64 blockout   64x64 tiles      00  "
subtitle: !scr "scenario 0    frame-sync test            "
}
; Together the two 128-entry arrays occupy one whole page. Placing
; the actor counters after them avoids a carry on rows 110..127.
!if WALK {
    !if * > $0c00 { !error "IRQ data crosses row-address page" }
    * = $0c00
}
cache_lo: !for row,0,127 { !byte (row & 1)*128 }
cache_hi: !for row,0,127 { !byte $80+(row >> 1) }
!if WALK = 0 {
tile_lo: !for row,0,63 { !byte <($c000+row*64) }
tile_hi: !for row,0,63 { !byte >($c000+row*64) }
}
!if WALK {
actor_x: !fill 8,0
actor_y: !fill 8,0
collisions: !word 0
    ; Include the extra left column fetched during a fine scroll.
    FIELD_COLUMN = 3
} else {
    FIELD_COLUMN = 4
}
screen_lo: !for row,0,17 { !byte <($4400+(row+FIELD_ROW)*40+FIELD_COLUMN) }
screen_hi: !for row,0,17 { !byte >($4400+(row+FIELD_ROW)*40+FIELD_COLUMN) }
!if WALK = 0 {
hud_lo: !byte <$7cd8,<$7db0,<$7e38,<$7e50,<$7e68,<$7e80,<$7e98,<$7eb0
hud_hi: !byte >$7cd8,>$7db0,>$7e38,>$7e50,>$7e68,>$7e80,>$7e98,>$7eb0
}
pixel_bits: !byte 128,64,32,16,8,4,2,1
bitmap_row_lo: !for row,0,39 { !byte <(HUD_BITMAP+(row >> 3)*320+(row & 7)) }
bitmap_row_hi: !for row,0,39 { !byte >(HUD_BITMAP+(row >> 3)*320+(row & 7)) }
; COMPOSITE selects resident pair fonts; it never calls render_glyphs.
; Keep the legacy renderer/table byte-identical in the older benchmarks.
!if COMPOSITE = 0 {
!align 255,0
glyph_table: !binary "build/stress/assets/glyphs.bin"
}
