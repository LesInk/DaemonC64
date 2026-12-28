; Directed edges. The trigger is reached by a successful player step.
; Each pan reads the frozen world, including creatures that moved off screen.
; The original anchor tour pans diagonally. The dungeon pans along the
; corridor axis at four pixels per frame. Both use one frozen-row kernel.
!if WALK = 0 {
a_min_x: !byte 0
a_min_y: !byte 0
a_len: !byte 0
a_progress: !byte 0
a_strip_x: !byte 0
a_strip_y: !byte 0
}
!if WALK = 0 { a_prep_row: !byte 0 }
!if WALK {
PAN_BASE = $6000
} else {
PAN_BASE = $c000
a_group_hi: !for i,0,27 { !byte $cc+(i >> 3) }
a_group_lo: !for i,0,27 { !byte (i & 7)*32 }
}
!if WALK = 0 {
; The input script supplies a direction only. Test the resulting world
; position against exits for this anchor, never a frame number or path index.
a_check_doors:
!if DUNGEON {
    ; Index by facing and current room. No linear scan of all 384 exits.
    ldx a_anchor
    lda a_dir
    beq a_east
    cmp #1
    beq a_south
    cmp #2
    beq a_west
    lda a_door_x_3,x
    cmp a_x
    bne a_no_exit
    lda a_door_y_3,x
    cmp a_y
    bne a_no_exit
    lda a_door_to_3,x
    jmp a_start_pan
a_east:
    lda a_door_x_0,x
    cmp a_x
    bne a_no_exit
    lda a_door_y_0,x
    cmp a_y
    bne a_no_exit
    lda a_door_to_0,x
    jmp a_start_pan
a_south:
    lda a_door_x_1,x
    cmp a_x
    bne a_no_exit
    lda a_door_y_1,x
    cmp a_y
    bne a_no_exit
    lda a_door_to_1,x
    jmp a_start_pan
a_west:
    lda a_door_x_2,x
    cmp a_x
    bne a_no_exit
    lda a_door_y_2,x
    cmp a_y
    bne a_no_exit
    lda a_door_to_2,x
    jmp a_start_pan
a_no_exit:
    rts
} else {
    ldx #A_DOORS-1
a_check_door:
    lda a_anchor
    cmp a_door_from,x
    bne a_next_door
    lda a_x
    cmp a_door_x,x
    bne a_next_door
    lda a_y
    cmp a_door_y,x
    bne a_next_door
    lda a_dir
    cmp a_door_dir,x
    bne a_next_door
    lda a_door_to,x
    jmp a_start_pan
a_next_door:
    dex
    bpl a_check_door
    rts

}
}
!if DUNGEON {
a_pan_width: !byte 0
!if WALK = 0 {
a_pan_height: !byte 0
a_vertical_pan: !byte 0
}
}
a_start_pan:
    sta a_target
!if WALK {
    dec $01
    jsr remember_view
    inc $01
    jsr cancel_tip
    lda #0
    sta tip_rows
    lda a_target
    jsr set_view
} else {
    tax
}
    lda coarse_x
    cmp a_anchor_x,x
    bcc +
    lda a_anchor_x,x
+
    sta a_min_x
    lda coarse_y
    cmp a_anchor_y,x
    bcc +
    lda a_anchor_y,x
+
    sta a_min_y
!if DUNGEON {
    ; Pack only the swept rectangle. Leave room for the extra column
    ; used by D016. Half-steps use the next row within this rectangle.
    lda #32
    sta a_pan_width
    lda #18
    sta a_pan_height
    lda #0
    sta a_vertical_pan
    lda coarse_x
    cmp a_anchor_x,x
    bne a_horizontal_distance
    inc a_vertical_pan
    lda coarse_y
    sec
    sbc a_anchor_y,x
    bcs +
    eor #255
    clc
    adc #1
+
    pha
    clc
    adc #18
    sta a_pan_height
    pla
    jmp a_distance
a_horizontal_distance:
}
    lda coarse_x
    sec
    sbc a_anchor_x,x
    bcs +
    eor #255
    clc
    adc #1
+
!if DUNGEON {
    pha
    clc
    adc #32
    sta a_pan_width
    pla
a_distance:
}
    asl
    sta a_len
    lda #0
    sta a_progress
    sta a_prep_row
    sta grid_fx_enable
    lda #1
    sta a_mode
    rts

a_camera_step:
    lda a_mode
    cmp #1
    bne a_scroll
!if WALK { jsr map_reveal_slice }
!if DUNGEON {
    jsr a_pack_row
    lda a_prep_row
    cmp a_pan_height
    beq a_ready_pan
    jsr a_pack_row
    lda a_prep_row
    cmp a_pan_height
a_ready_pan:
} else {
    ; Compile two rows per frozen frame. 53 by 28 includes the extra
    ; horizontal cell and the longest diagonal's complete swept rectangle.
    jsr a_pack_row
    jsr a_pack_row
    lda a_prep_row
    cmp #28
}
    bne +
    inc a_mode
!if WALK {
    ; Vertical copies always start at strip column zero. Invalidate
    ; the horizontal cache so the first step and every jump draw fully.
    lda #10
    ldx a_vertical_pan
    bne ++
    lda #$ff
++
    sta a_strip_x
    lda smooth
    beq a_jump
    lda a_vertical_pan
    beq pan_first_pages
    lda coarse_y
    cmp a_min_y
    beq +
    ; The first upward step shifts all 18 rows. Stage its last half
    ; row now, while row 19 is still hidden by the bitmap split.
    ldx a_pan_height
    dex
    jmp a_bottom
a_jump:
    ; Publish only the destination on the first copy frame.
    lda a_len
    sec
    sbc #1
    sta a_progress
pan_first_pages:
    ; A jump skips the edge frames. Downward jumps start at the far
    ; end of the strip, upward and horizontal jumps at its first row.
    ldx #0
    lda coarse_y
    cmp a_min_y
    bne pan_jump_pages
    lda a_pan_height
    sec
    sbc #18
    tax
pan_jump_pages:
    jmp pan_pages
}
+
    rts

a_scroll:
    inc a_progress
!if WALK {
    lda a_vertical_pan
    bne a_vertical_offset
    ; A horizontal half step often changes only D016. If the 33
    ; columns already match, keep them and publish the new fine X.
    ; Use the actual strip position so both directions and jumps work.
    lda a_progress
    ldy coarse_x
    cpy a_min_x
    beq +
    lda a_len
    sec
    sbc a_progress
+
    lsr
    ldx #3
    bcs +
    ldx #7
+
    stx fine_back
    clc
    adc #10                  ; copy_band counts down from column 10
    cmp a_strip_x
    beq a_painted
    sta a_strip_x
    bne a_aligned
a_vertical_offset:
    lda a_progress
    ldy coarse_y
    cpy a_min_y
    beq +
    lda a_len
    sec
    sbc a_progress
+
    lsr
    tax                      ; whole rows
    lda #0
    rol
    asl                      ; four-pixel step selects VIC phase 2
    sta s_phase_back
} else {
!if DUNGEON {
    lda #0
    sta a_strip_x
    sta a_strip_y
    sta s_phase_back
    lda #7
    sta fine_back
    lda a_vertical_pan
    bne a_vertical_offset
}
    ldx a_target
    lda a_progress
    ldy coarse_x
    cpy a_min_x
    beq +
    lda a_len
    sec
    sbc a_progress
+
    lsr
    sta a_strip_x
    lda #7
    bcc +
    lda #3
+
    sta fine_back
!if DUNGEON {
    jmp a_aligned
a_vertical_offset:
}
    lda a_progress
    ldy coarse_y
    cpy a_min_y
    beq +
    lda a_len
    sec
    sbc a_progress
+
!if DUNGEON { asl }
    pha
    and #3
    sta s_phase_back
    pla
    lsr
    lsr
    sta a_strip_y
}
!if WALK {
    ; The main 18 rows only change every other vertical frame.
    ; Down: update the bottom edge on half steps, all rows on whole
    ; steps. Up: preload the next edge on whole steps while hidden.
    ; Jumps and arrival always repaint the complete aligned screen.
    lda a_progress
    cmp a_len
    beq a_aligned
    lda coarse_y
    cmp a_min_y
    bne a_up
    lda s_phase_back
    beq a_aligned
    inx
    bne a_pan_edge_row
a_up:
    lda s_phase_back
    bne a_aligned
a_pan_edge_row:
    txa
    clc
    adc #17
    tax
    jsr a_bottom
    jmp a_painted
a_aligned:
} else {
    ; Empty upper halves borrow the incoming glyph color only while
    ; scrolling. Restore gray when exactly aligned, including on arrival.
    lda s_phase_back
    beq a_aligned
!for i,4,19 {
    lda a_fringe+i-4
    sta a_palette+i
}
    jmp a_paint
a_aligned:
    lda #12
!for i,4,19 { sta a_palette+i }
a_paint:
}
    jsr a_draw_strip
a_painted:
    lda a_progress
    cmp a_len
    beq a_arrive
!if WALK = 0 {
    cmp #5
    bcs a_pan_done
    inc a_probe
}
    rts
a_arrive:
!if WALK = 0 { inc a_probe }
!if WALK {
    lda a_target
    sta a_anchor
    lda a_anchor_x
    sta coarse_x
    lda a_anchor_y
    sta coarse_y
} else {
    ldx a_target
    stx a_anchor
    lda a_anchor_x,x
    sta coarse_x
    lda a_anchor_y,x
    sta coarse_y
}
!if DUNGEON & (WALK = 0) { jsr a_room_number }
    lda #0
    sta a_mode
    inc a_transitions
    bne a_pan_done
    inc a_transitions+1
a_pan_done:
    rts

!if WALK {
; A half step shows the top four pixels of row 19. On line 211
; the VIC fetches row 19 again, this time from the HUD matrix.
a_bottom:
    ; Patch the next copy before waiting for the beam. Downward steps
    ; start 17 rows before the edge. Upward steps start 18 before it.
    txa
    pha
    sec
    sbc #17
    ldx coarse_y
    cpx a_min_y
    beq +
    sec
    sbc #1
+
    tax
    jsr pan_pages
    pla
    tax
    jsr strip_pointers
    lda coarse_y
    cmp a_min_y
    beq +
    lda a_progress
    beq +                    ; the first upward edge is still hidden
    ; The previous half-step is still fetching row 19 at line 207.
    ; Only recycle that row after the HUD interrupt on this light frame.
-
    lda $d012
    cmp #212
    bcc -
+
    ldy #32
-
    lda (dstptr),y
    sta $4400+19*40+3,y
    lda (map_a),y
    sta $d800+19*40+3,y
    dey
    bpl -
    rts
}
a_pack_row:
    lda a_prep_row
    clc
    adc a_min_y
    tax
    lda cache_lo,x
    clc
    adc a_min_x
!if WALK = 0 {
    sta a_first
    lda cache_hi,x
    sta a_first+1
    lda cache_lo+1,x
    clc
    adc a_min_x
    sta a_second
    lda cache_hi+1,x
    sta a_second+1
} else {
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    ldx a_prep_row
    jsr strip_pointers
    ldy a_pan_width
    jsr draw_ground
    inc a_prep_row
    rts
}
!if WALK = 0 {
    ldx a_prep_row
    lda a_strip_lo,x
    sta a_strip
    lda a_strip_hi,x
    sta a_strip+1
!if DUNGEON { ldy a_pan_width } else { ldy #52 }
a_pack_cell:
    lda (a_first),y
    tax
    lda a_group_lo,x
    sta a_pair
    lda a_group_hi,x
    sta a_pair+1
    lda (a_second),y
    tax
    sty g_tmp
    txa
    tay
    lda (a_pair),y
    ldy g_tmp
    sta (a_strip),y
    cmp #255
    bne +
    inc a_fault
+
    dey
    bpl a_pack_cell
    inc a_prep_row
    rts
}

!if WALK = 0 {
a_fringe: !binary "build/stress/assets/anchor-colors.bin",16,4
a_strip_lo: !for i,0,31 { !byte <(PAN_BASE+64*i) }
a_strip_hi: !for i,0,31 { !byte >(PAN_BASE+64*i) }
a_draw_strip:
    ; No indexed page crossings: the maximum offset is 20+32 in a
    ; 64-byte aligned row. Only the camera uses these zero-page pointers.
    ldx a_strip_y
!for i,0,17 {
    lda a_strip_lo+i,x
    sta $02+i*2
    lda a_strip_hi+i,x
    sta $03+i*2
}
    jmp a_copy_strip
}
