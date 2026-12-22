; Each missile uses world coordinates in units of 1/256 of a character.
; A signed 8-bit velocity moves at most 3.5 pixels per update. The missile
; keeps its trajectory across camera changes and never skips a wall cell.
aim_x: !byte 0
aim_y: !byte 0
aim_valid: !byte 0
aim_dx: !byte 0
aim_dy: !byte 0
aim_sign_x: !byte 0
aim_sign_y: !byte 0
aim_major: !byte 0
aim_minor: !byte 0
aim_speed: !byte 0
aim_vx: !byte 0
aim_vy: !byte 0
aim_octant: !byte 0
aim_vertical: !byte 0
aim_ratio: !byte 0
player_aim:
    lda a_x
    sec
    sbc coarse_x
    asl
    asl
    asl
    adc #8
    sta g_tmp
    lda aim_x
    sec
    sbc g_tmp
    sta aim_dx
    lda #0
    sbc #0
    sta aim_sign_x
    lda a_y
    sec
    sbc coarse_y
    asl
    asl
    asl
    adc #8
    sta g_tmp
    lda aim_y
    sec
    sbc g_tmp
    sta aim_dy
    lda #0
    sbc #0
    sta aim_sign_y
    lda #112
    sta aim_speed
aim_vector:
    bit aim_sign_x
    bpl +
    lda #0
    sec
    sbc aim_dx
    sta aim_dx
+
    bit aim_sign_y
    bpl +
    lda #0
    sec
    sbc aim_dy
    sta aim_dy
+
    lda #0
    sta aim_vertical
    tax
    lda aim_dx
    cmp aim_dy
    bcc aim_steep
    sta aim_major
    lda aim_dy
    sta aim_minor
    bit aim_sign_x
    bpl aim_angle
    ldx #4
    bne aim_angle
aim_steep:
    inc aim_vertical
    lda aim_dy
    sta aim_major
    lda aim_dx
    sta aim_minor
    ldx #2
    bit aim_sign_y
    bpl aim_angle
    ldx #6
aim_angle:
    lda aim_major
    lsr
    cmp aim_minor
    bcs +
    ldx #1
    bit aim_sign_x
    bpl aim_down
    ldx #3
aim_down:
    bit aim_sign_y
    bpl +
    txa
    eor #6
    tax
+
    stx aim_octant
    ; Compute floor(minor*speed/major) using binary long division.
    ; Speeds are multiples of 16. A seven-bit fraction is sufficient.
    lda aim_minor
    cmp aim_major
    bcc aim_divide
    lda aim_speed
    bne aim_components
aim_divide:
    ldx #7
    ldy #0
    sty aim_ratio
-
    asl
    bcs +
    cmp aim_major
    bcc aim_bit
+
    sbc aim_major
    sec                         ; a ninth remainder bit also counts as a 1
aim_bit:
    rol aim_ratio
    dex
    bne -
    ; 112/128, 64/128 and 48/128.
    lda aim_ratio
    lsr
    lsr
    lsr
    sta g_tmp
    lda aim_ratio
    ldx aim_speed
    cpx #112
    beq aim_fast
    lsr
    cpx #64
    beq aim_components
aim_fast:
    sec
    sbc g_tmp
aim_components:
    ldx aim_vertical
    sta aim_vy
    ldy aim_speed
    sty aim_vx
    cpx #0
    beq +
    sta aim_vx
    sty aim_vy
+
    bit aim_sign_x
    bpl +
    lda #0
    sec
    sbc aim_vx
    sta aim_vx
+
    bit aim_sign_y
    bpl +
    lda #0
    sec
    sbc aim_vy
    sta aim_vy
+
    rts

; Anchor position is the upper-left cell. Odd footprints start at +0.5.
shot_spawn:
    ldx shot_cursor
    ldy #16
-
    inx
    txa
    and #15
    tax
    lda shot_life,x
    beq shot_found
    dey
    bne -
    rts
shot_found:
    stx shot_cursor
    ldy cast_type
    tya
    sta shot_type,x
    lda ranges,y
    sta shot_life,x
    ldy shooter
    lda a_size,y
    lsr
    sta g_tmp
    lda #0
    ror
    sta shot_fx,x
    sta shot_fy,x
    lda a_x,y
    clc
    adc g_tmp
    sta shot_x,x
    lda a_y,y
    clc
    adc g_tmp
    sta shot_y,x
    lda aim_octant
    clc
    adc spread
    and #7
    tay
    jsr missile_sprite
    lda spread
    bne spawn_fixed
    ; The second projectile occupies its slot immediately but waits
    ; three missile updates before leaving the same launch point.
    lda cast_type
    cmp #1
    bne spawn_precise
    lda rays_left
    cmp #1
    bne spawn_precise
    lda #$82
    sta shot_life,x
spawn_precise:
    lda cast_type
    cmp #3
    bcc +
    cmp #6
    bcc spawn_fixed
+
    lda aim_vx
    sta shot_vx,x
    lda aim_vy
    sta shot_vy,x
    rts
spawn_fixed:
    lda fixed_x,y
    sta shot_vx,x
    lda fixed_y,y
    sta shot_vy,x
    lda cast_type
    cmp #8
    bne +
    lda cone_x,y
    sta shot_vx,x
    lda cone_y,y
    sta shot_vy,x
+
    rts
ranges: !byte 36,36,32,32,32,36,52,80,20,88
fixed_x: !byte 112,79,0,-79,-112,-79,0,79
fixed_y: !byte 0,79,112,79,0,-79,-112,-79
cone_x: !byte 64,45,0,-45,-64,-45,0,45
cone_y: !byte 0,45,64,45,0,-45,-64,-45
spread: !byte 0
shooter: !byte 0
cast_type: !byte 0
