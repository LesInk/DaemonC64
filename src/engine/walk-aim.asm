; Signed screen-space vector from knight center to last playfield target.
; One shared integer line accumulator advances the bolt, both directions
; of Twin and the central ray of Fan. Retain 8-way artwork for the sprites.
aim_x: !byte 0
aim_y: !byte 0
aim_valid: !byte 0
aim_dx: !byte 0
aim_dy: !byte 0
aim_major: !byte 0
aim_minor: !byte 0
aim_error: !byte 0
aim_vertical: !byte 0
aim_vx: !byte 0
aim_vy: !byte 0
aim_sign_x: !byte 0
aim_sign_y: !byte 0
aim_vector:
    ; Radial spells have fixed axes, independent of the mouse angle.
    lda walk_power
    cmp #3
    bcc +
    lda #0
    sta aim_major
    sta walk_facing
    rts
+
    lda aim_valid
    beq aim_default
    lda #1
    sta aim_sign_x
    sta aim_sign_y
    lda aim_x
    sec
    sbc walk_origin_x
    bcs +
    ldx #255
    stx aim_sign_x
    eor #255
    clc
    adc #1
+
    sta aim_dx
    lda aim_y
    sec
    sbc walk_origin_y
    bcs +
    ldx #255
    stx aim_sign_y
    eor #255
    clc
    adc #1
+
    sta aim_dy
    ora aim_dx
    bne aim_choose
aim_default:
    ; Without a target (or exactly over the knight) use WASD facing.
    lda a_dir
    asl
    sta walk_facing
    lda #0
    sta aim_major
    rts
aim_choose:
    ; Start with the dominant cardinal heading, then turn one octant
    ; toward the minor component for diagonal artwork and the fan wings.
    lda #0
    sta aim_vertical
    ldx #0
    lda aim_dx
    cmp aim_dy
    bcc aim_y_major
    sta aim_major
    lda aim_dy
    sta aim_minor
    bit aim_sign_x
    bpl +
    ldx #4
+
    jmp aim_octant
aim_y_major:
    inc aim_vertical
    lda aim_dy
    sta aim_major
    lda aim_dx
    sta aim_minor
    ldx #2
    bit aim_sign_y
    bpl +
    ldx #6
+
aim_octant:
    lda aim_major
    lsr
    sta aim_error
    cmp aim_minor
    bcs aim_heading
    ldx #1
    bit aim_sign_x
    bpl +
    ldx #3
+
    bit aim_sign_y
    bpl aim_heading
    txa
    eor #6
    tax
aim_heading:
    txa
    and #7
    sta walk_facing
    rts

; Called once per volley tick. Take three unit steps along the major
; axis, handling 9-bit error sums for long shots across the full screen.
aim_advance:
    lda aim_major
    beq aim_done
    lda aim_sign_x
    sta aim_vx
    asl
    clc
    adc aim_vx
    sta aim_vx
    lda aim_sign_y
    sta aim_vy
    asl
    clc
    adc aim_vy
    sta aim_vy
    ldx aim_vertical
    ldy #3
    lda aim_error
-
    clc
    adc aim_minor
    bcs +
    cmp aim_major
    bcc aim_skip
+
    sbc aim_major
    jmp aim_more
aim_skip:
    pha
    ; X is zero for a horizontal major axis. For a vertical one, the
    ; minor component is X, so select it explicitly.
    cpx #0
    bne aim_trim_x
    lda aim_vy
    sec
    sbc aim_sign_y
    sta aim_vy
    jmp aim_trimmed
aim_trim_x:
    lda aim_vx
    sec
    sbc aim_sign_x
    sta aim_vx
aim_trimmed:
    pla
aim_more:
    dey
    bne -
    sta aim_error
aim_done:
    rts

aim_step:
    lda aim_major
    beq aim_fixed
    lda walk_power
    beq aim_forward
    cmp #2
    bcc aim_twin
    bne aim_fixed
    cpx #1
    beq aim_forward
aim_fixed:
    ldy g_fx_dir,x
    lda g_fx_x,x
    clc
    adc g_efdx,y
    sta g_fx_x,x
    lda g_fx_y,x
    clc
    adc g_efdy,y
    sta g_fx_y,x
    rts
aim_twin:
    cpx #0
    beq aim_forward
    lda g_fx_x,x
    sec
    sbc aim_vx
    sta g_fx_x,x
    lda g_fx_y,x
    sec
    sbc aim_vy
    sta g_fx_y,x
    rts
aim_forward:
    lda g_fx_x,x
    clc
    adc aim_vx
    sta g_fx_x,x
    lda g_fx_y,x
    clc
    adc aim_vy
    sta g_fx_y,x
    rts

; Slot zero belongs to the cursor in all three screen regions. Publish
; projectile zero through slot seven. Only an eight-ray nova shares this
; slot, alternating the two rays each frame until one leaves the view.
aim_slots:
    lda grid_fx_enable
    lsr
    bcc aim_done
    and #$40
    beq aim_copy
    lda walk_life
    and #1
    bne aim_done
aim_copy:
    lda actor_x
    sta actor_x+7
    lda actor_y
    sta actor_y+7
    lda grid_fx_pointer
    sta grid_fx_pointer+7
    lda grid_fx_enable
    ora #$80
    sta grid_fx_enable
    lda grid_fx_msb
    lsr
    lda grid_fx_msb
    and #$7f
    bcc +
    ora #$80
+
    sta grid_fx_msb
    rts
