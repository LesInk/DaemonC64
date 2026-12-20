; Single-scenario anchor stress target. Shared benchmark owns the raster,
; CIA timing, screen guards, effects scheduler and HUD. Unlike the continuous
; renderer, this target keeps one physical matrix and one physical VIC bank.
s_vic_back: !byte $12
c_bank_back: !byte 2
c_bank_front: !byte 2
c_front_back: !byte 0
c_hold_display: !byte 0
c_need_color: !byte 0
c_color_seq: !byte 0
c_start_seq: !byte 0
c_end_seq: !byte 0
c_extra_color: !byte 0
c_display_seq: !byte 0
c_capture_seq: !byte 0
c_late_publications: !word 0
c_peak_step: !word 0
c_map_static: !byte 0
COMPOSITE_COLOR_CYCLES = 0
!if WALK {
; Indexed by display mode: aligned, paused map, four-pixel Y offset.
; Mode 2 moves the badlines by four lines without changing the font.
a_fonts:    !byte $12,$18,$12
walk_blank: !byte $7b,$7b,$7f
walk_y:     !byte $1b,$1b,$1f
} else {
c_ptr_bank1: !byte 64,65,66,67,68,69,70,71
a_fonts: !byte $12,$16,$18,$1a
}
grid_init:
c_restore_compressed_hud:
c_apply_colors:
    rts
grid_publication:
    lda a_probe
    beq +
    lda #0
    sta a_probe
a_checkpoint:
    rts
+
    rts
c_apply_live_patch:
    lda #0
    rts

; A pan advances the camera clock. The tour updates each effect per tick.
; Play mode alternates shot groups and schedules monsters within a budget.
a_play: !word 0
a_frozen: !word 0
a_transitions: !word 0
a_anchor: !byte 0
a_target: !byte 0
a_mode: !byte 0
a_path: !byte 0
!if DUNGEON {
a_leg_step: !byte 0
A_SAVED = $f400
} else {
A_SAVED = $c800
}
a_fault: !byte 0
a_cursor: !byte 1
a_next: !byte 0
a_queue: !byte 0
a_probe: !byte 0
a_tick: !byte 0
grid_reset:
!if DUNGEON & (WALK = 0) { jsr a_room_number }
    lda #7
    sta fine_back
    sta fine_front
    lda a_anchor_x
    sta coarse_x
    lda a_anchor_y
    sta coarse_y
    ldx #EFFECT_COUNT-1
a_init_fx:
    lda g_fx_start_x,x
    sta g_fx_x,x
    lda g_fx_start_y,x
    sta g_fx_y,x
    txa
    and #7
    sta g_fx_dir,x
    dex
    bpl a_init_fx
    ; Every spawn is on bare floor, except the scripted knight on lane 27.
    lda #0
    tax
-
!if DUNGEON {
!if WALK {
!for page,0,3 { sta A_SAVED+256*page,x }
    cpx #160
    bcs +
    sta $f800,x
+
} else { !for page,0,8 { sta A_SAVED+256*page,x } }
} else {
!for page,0,3 { sta A_SAVED+256*page,x }
}
    inx
    bne -
!if WALK {
    ; No reserved cells under the knight, including at the initial spawn.
    sta grid_fx_enable
-
    lda boot_inks,x
    sta a_tint,x
    lda boot_words,x
    sta power_words,x
    inx
    bne -
    jsr mouse_init
    jsr game_init
    jsr init_hud
    jsr new_adventure
    jsr recalc
    jsr refresh_scales
    jmp orb_init
} else {
    lda #27
!for plane,0,3 { sta A_SAVED+plane*(CREATURE_COUNT+1) }
}
    ; Boot-time full redraw. Subsequent stationary updates patch dirty cells.
    ldx #0
a_initial_row:
!if WALK { jsr a_restore_row : jmp a_restore_next
a_restore_row:
}
    stx row_index
    txa
    clc
    adc coarse_y
    tax
    lda cache_lo,x
    clc
    adc coarse_x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    ldx row_index
    lda screen_lo,x
    sec
    sbc #1
    sta dstptr
    sta map_a
    lda screen_hi,x
    sbc #0
    sta dstptr+1
    clc
    adc #$94
    sta map_a+1
    ldy #32
-
    lda (srcptr),y
    tax
    lda a_single,x
    sta (dstptr),y
    lda a_tint,x
    sta (map_a),y
    dey
    bpl -
    ldx row_index
!if WALK { rts
a_restore_next:
}
    inx
    cpx #18
    bne a_initial_row
    rts

a_step:
!if WALK {
    jsr mouse_read
    lda a_mode
    cmp #2
    bne +
    ; The strip copy leaves room for a short Q/E scan. Retain the
    ; rising edges and apply them when gameplay resumes.
    jsr pan_drink
    jsr audio_tick
    jmp input_done
+
    jsr walk_scan
    lda travel_edge
    ora stair_cmd
    beq +
    jsr depth_input
    jmp check_overlays
+
    jsr panel_input
check_overlays:
    lda panel
    ora repaint
    ora generating
    beq +
    jsr audio_tick
    jsr orb_step
    jmp input_done
+
    jsr game_ui
input_done:

}
    inc step_count
    bne +
    inc step_count+1
+
    inc render_count
    bne +
    inc render_count+1
+
!if WALK {
    lda generating
    beq +
    jmp generate_tick
+
    lda panel
    ora repaint
    beq +
    jmp panel_tick
+
    lda map_mode
    beq +
    jmp map_frame
+
    lda game_started
    beq game_idle
    lda health
    bne +
game_idle:
    rts
+
}
    lda a_mode
    beq a_gameplay
    inc a_frozen
    bne +
    inc a_frozen+1
+
    jmp a_camera_step
a_gameplay:
!if WALK = 0 {
    lda #255
    sta grid_fx_enable
}
    lda a_play
    and #31
    sta a_tick
    inc a_play
    bne +
    inc a_play+1
+
!if WALK = 0 { jsr grid_effects }
    lda #0
    sta a_queue
!if WALK {
    jsr walk_step
    lda stair_cmd
    ora panel
    bne a_publish
    lda a_mode
    bne a_publish
    dec $01
    jsr combat_step
    inc $01
    jsr game_present
    jmp a_publish
} else {
    ldx a_tick
    lda a_count,x
    clc
    adc a_cursor
    sta a_next
a_group:
    ldx a_cursor
    jsr a_move
    inc a_cursor
    lda a_cursor
    cmp a_next
    bne a_group
    ; The dungeon uses every nonzero byte ID. Advancing after ID 255
    ; wraps the cursor and the exclusive group end to zero together.
    cmp #<(CREATURE_COUNT+1)
    bne +
    lda #1
    sta a_cursor
+

    lda a_tick
    and #7
    bne a_no_hero
    ldx a_path
    lda a_walk_dir,x
    sta a_dir
    ldx #0
    jsr a_move
    jsr a_check_doors
!if DUNGEON {
    ; A 1,524-step circuit fits in 144 direction/run-length records.
    ldx a_path
    inc a_leg_step
    lda a_leg_step
    cmp a_walk_len,x
    bne a_publish
    lda #0
    sta a_leg_step
}
    inc a_path
    lda a_path
    cmp #A_PATH_LEN
    bne a_publish
    lda #0
    sta a_path
    beq a_publish
a_no_hero:
    cmp #2
    bne a_publish
    jsr hud_step
    jsr skill_step
    jsr top_step
}
a_publish:
    ; Wait until the last playfield fetch. Both colors and glyphs commit
    ; in the lower border, with the wait inside the measured frame budget.
    lda a_queue
    beq a_play_done
-
    lda $d011
    bmi +
    lda $d012
    cmp #212
    bcc -
+
    jsr a_flush
a_play_done:
!if WALK { jmp player_tint }
    ; Initial loot coverage and uncovering, then each departure.
    lda a_play+1
    bne +
    lda a_play
    cmp #1
    beq a_probe_now
    cmp #33
    beq a_probe_now
+
    lda a_mode
    beq +
a_probe_now:
    inc a_probe
+
    rts

!if DUNGEON & (WALK = 0) {
; The camera anchor can change within a single chamber. Translate it to
; a physical room ID before displaying the one-based number and footprint.
a_room_number:
    ldx a_anchor
    ldy a_room_id,x
    lda a_room_width,y
    sta $443b
    lda a_room_height,y
    sta $443d
    tya
    clc
    adc #1
    ldx #48
-
    cmp #100
    bcc +
    sbc #100
    inx
    bne -
+
    stx $442f
    ldx #48
-
    cmp #10
    bcc +
    sbc #10
    inx
    bne -
+
    stx $4430
    adc #48
    sta $4431
    rts
}
!if WALK {
    !source "src/engine/walk.asm"
    !source "src/engine/mouse.asm"
    !source "src/engine/game.asm"
    !source "src/engine/adventure.asm"
}
!if * > $2000 { !error "Anchor front overlaps copy kernel" }
* = $2000
; One 6510 LAX loads the screen code into A for the matrix and X for color.
; Each row starts with its own zero-page pointer into a frozen 64-wide strip.
; Work follows the raster from top to bottom after the VIC latched each row.
a_copy_strip:
!for r,0,17 {
    ldy a_strip_x
!for col,0,32 {
    lax ($02+2*r),y
    sta $4400+(r+FIELD_ROW)*40+3+col
    lda a_palette,x
    sta $d800+(r+FIELD_ROW)*40+3+col
!if col < 32 { iny }
}
}
    rts
!if * > $3c00 { !error "Anchor copy kernel overlaps ABI" }
