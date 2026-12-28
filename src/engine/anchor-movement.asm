; Stable world IDs 1..CREATURE_COUNT. 1..16 and 25 are solid. In the game,
; 17..24 and 26..30 are passable loot, stairs or wall trim. 31 is rock. The tour
; reserves 27 for the scripted hero. Check only the leading
; edge of a cardinal step: the rest overlaps the actor's own legal footprint.
!if WALK {
a_move_region:
}
a_dx: !byte 1,0,255,0
a_dy: !byte 0,1,0,255
a_move:
    stx a_actor
!if WALK = 0 {
    inc a_turns,x
    bne +
    inc a_turns_hi,x
+
}
    lda a_size,x
    sta a_n
    sta a_width
    sta a_height
    ldy a_dir,x
    lda a_x,x
    sta a_left
    sta a_oldx
    clc
    adc a_dx,y
    sta a_newx
    lda a_y,x
    sta a_top
    sta a_oldy
    clc
    adc a_dy,y
    sta a_newy
    tya
    and #1
    bne a_vertical
    inc a_width
    cpy #0
    bne a_left_step
    lda a_oldx
    clc
    adc a_n
    bne a_column
a_left_step:
    lda a_newx
    sta a_left
a_column:
    sta a_edge
    ldx a_oldy
    jmp a_edge_probe
a_vertical:
    inc a_height
    cpy #1
    bne a_up_step
    lda a_oldy
    clc
    adc a_n
    tax
    jmp a_edge_row
a_up_step:
    ldx a_newy
    stx a_top
a_edge_row:
    lda a_oldx
    sta a_edge
a_edge_probe:
    lda a_n
    sta g_tmp
a_edge_probe_cell:
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    ldy a_edge
    lda (srcptr),y
    beq a_open
!if WALK {
    ; The second half of the tint page has room for the 65 world
    ; movement classes. Gear and pose IDs above them are passable.
    cmp #65
    bcs a_open
    tay
    lda terrain_class,y
    bmi a_blocked
    cmp #$40
    bcc a_open
    lda a_actor                ; reserve entrance, fire and portal for player
    bne a_blocked
} else {
    cmp #17
    bcc a_blocked
    cmp #25
    beq a_blocked
    cmp #27
    bne a_open
    lda a_actor
    bne a_blocked
}
a_open:
    dec g_tmp
    beq a_allowed
    lda a_n
    cmp a_width
    beq +
    inx
    jmp a_edge_probe_cell
+
    inc a_edge
    jmp a_edge_probe_cell
a_blocked:
    inc collisions
    bne +
    inc collisions+1
+
    ldx a_actor
    bne +
!if WALK {
    ; A solid monster or wall is normal. Retain facing for the next cast.
    rts
} else {
    inc a_fault
}
+
    lda a_dir,x
    clc
    adc #1
    and #3
    sta a_dir,x
    rts

a_allowed:
!if WALK { lda a_actor : beq + : jsr actor_relink
+
}
    ldx a_actor
    lda a_newx
    sta a_x,x
    lda a_newy
    sta a_y,x
!if WALK = 0 {
    lda a_shape,x
    asl
    asl
    asl
    clc
    adc a_shape,x
    sta a_art_index
}
    lda a_n
    cmp #2
    beq a_two
    bcc +
    jmp a_three
+
    jmp a_one

; Save the actual ground beneath every occupied cell. Restore the complete
; old rectangle before capturing the new one, including overlapping steps.
; X is the actor ID except while indexing the five compact 3x3 planes.
!macro a_stamp .n {
!for pass,0,1 {
!if WALK & (pass = 1) {
    ; Dead monsters stop after restoring their underlay. ID 0 keeps
    ; a sentinel HP byte so the same stamp handles the knight.
    lda enemy_hp,x
    bne +
    jmp a_dirty
+
}
!for row,0,.n-1 {
!if WALK & (row > 0) {
    ; The next 128-cell row flips bit 7. Only odd rows cross pages.
    ; Back up by the width of the last span without disturbing X.
    lda srcptr
    eor #$80
    sta srcptr
    bmi +
    inc srcptr+1
+
    dey
    !if .n = 3 { dey }
} else {
!if pass = 0 { ldy a_oldy } else { ldy a_newy }
    lda cache_lo+row,y
    sta srcptr
    lda cache_hi+row,y
    sta srcptr+1
!if pass = 0 { ldy a_oldx } else { ldy a_newx }
}
!for col,0,.n-1 {
!if col { iny }
!if WALK & (row*.n+col >= 4) {
    ; At most one large monster in each group of eight IDs. Only these
    ; actors need the last five planes. Keep all nine cells independent.
    !if row*.n+col = 4 {
        txa
        lsr
        lsr
        lsr
        tax
    }
    !if pass = 0 {
        lda $f800+(row*.n+col-4)*32,x
        sta (srcptr),y
    } else {
        lda (srcptr),y
        sta $f800+(row*.n+col-4)*32,x
        ; Only the 3x3 shape reaches the compact planes. Keep X
        ; on the underlay slot throughout the last five cells.
        lda #actor_tiles[3][row*.n+col]
        sta (srcptr),y
    }
    !if row*.n+col = 8 { ldx a_actor }
} else {
!if pass = 0 {
    lda A_SAVED+(row*.n+col)*(CREATURE_COUNT+1),x
    sta (srcptr),y
} else {
    lda (srcptr),y
    sta A_SAVED+(row*.n+col)*(CREATURE_COUNT+1),x
!if WALK {
    ; Emit immediate world IDs. X stays on the actor even for the
    ; two medium shapes. Only cells that differ need a runtime test.
    !if (.n = 2) {
        !if actor_tiles[0][row*2+col] != actor_tiles[2][row*2+col] {
            lda #actor_tiles[0][row*2+col]
            cpx #0
            beq +
        }
    }
    lda #actor_tiles[.n][row*.n+col]
+
    sta (srcptr),y
} else {
    ldx a_art_index
    lda a_art+row*.n+col,x
    sta (srcptr),y
    ldx a_actor
}
}
}
}
}
}
    !if (WALK = 0) | (.n != 1) { jmp a_dirty }
}
a_two:
    +a_stamp 2
a_three:
    +a_stamp 3
a_one:
    +a_stamp 1

; Offscreen movement ends here. Test the union of both footprints, so an
; actor entering, leaving or straddling the viewport repairs all touched cells.
a_dirty:
!if WALK {
    ldx a_actor
    lda enemy_flash,x
    beq +
    lda #128
+
    sta red_bit
a_dirty_rect:
}
    lda a_left
    sec
    sbc coarse_x
    sta g_localx
    cmp #33
    bcc +
    cmp #253
!if WALK {
    bcs +
    rts
} else {
    bcc a_done
}
+
    lda a_top
    sec
    sbc coarse_y
    sta g_localy
    cmp #18
    bcc +
    cmp #253
    bcc a_done
+
    lda a_height
    sta a_rows
!if WALK {
    ; Compare the source column to an exclusive end. Every row in
    ; the dirty rectangle has the same bounds, even when clipped.
    lda a_left
    clc
    adc a_width
    sta a_columns
}
a_dirty_row:
    ldx g_localy
!if WALK { cpx tip_rows : bcc a_skip_row }
    cpx #18
    bcs a_skip_row
    lda screen_lo,x
!if WALK = 0 { sec : sbc #1 }
    sta dstptr
    lda screen_hi,x
!if WALK = 0 { sbc #0 }
    sta dstptr+1
    ldx a_top
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    ldy a_left
!if WALK = 0 {
    lda a_width
    sta a_columns
}
    lda g_localx
    sta g_tmp
    ldx a_queue
a_dirty_cell:
    lda g_tmp
    cmp #33
    bcs +
    adc dstptr
    sta $0200,x
    lda dstptr+1
    adc #0
    sta $0240,x
    lda (srcptr),y
!if WALK {
    ; Resolve both outputs before waiting for the bottom border.
    ; The world high bit denotes gear, the pose bits only affect actors.
    bpl ordinary_cell
    jsr queue_gear
    jmp store_cell
ordinary_cell:
    sty a_edge                ; the collision probe has finished
    ora red_bit
    bpl queue_pose
    and #127
    tay
    lda #2                    ; red damage flash
    bne queue_ink
queue_pose:
    tay
    lda a_tint,y
queue_ink:
    sta $02c0,x
    lda a_single,y
    ldy a_edge
store_cell:
}
    sta $0280,x
    inx
+
    iny
    inc g_tmp
!if WALK { cpy a_columns } else { dec a_columns }
    bne a_dirty_cell
    stx a_queue
a_skip_row:
    inc g_localy
    inc a_top
    dec a_rows
    bne a_dirty_row
a_done:
    rts

; Apply in simulation order so the last update to a cell wins.
a_flush:
    ldx #0
    ldy #0
!if WALK {
    ; Screen and color RAM share the low byte. The screen high
    ; byte never exceeds $47. CPX clears carry on every repeat.
    clc
-
    lda $0200,x
    sta dstptr
    sta map_a
    lda $0240,x
    sta dstptr+1
    adc #$94
    sta map_a+1
    lda $0280,x
    sta (dstptr),y
    lda $02c0,x
    sta (map_a),y
} else {
-
    lda $0200,x
    sta dstptr
    lda $0240,x
    sta dstptr+1
    ldy $0280,x
    lda a_single,y
    sta g_tmp
    lda a_tint,y
flush_color:
    ldy #0
    pha
    lda g_tmp
    sta (dstptr),y
    lda dstptr+1
    clc
    adc #$94
    sta dstptr+1
    pla
    sta (dstptr),y
}
    inx
    cpx a_queue
    bne -
    rts
