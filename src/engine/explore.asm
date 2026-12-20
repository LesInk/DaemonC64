; Discovery uses a 32x32 mask and an immutable wall bitmap at $7800.
; Reveal one row per frozen preparation frame. The live map is the AND
; of terrain with discovery. Never expose the rest of the destination.
map_mode: !byte 0                  ; 0 play, 3 opening, 1 open, 2 closing
map_line: !byte 0
map_mx: !byte 0
map_my: !byte 0
map_vx: !byte 0
map_vy: !byte 0
map_col: !byte 0
map_limit: !byte 0
map_row: !byte 0
map_index: !byte 0
map_init:
    ldx #0
-
    txa
    pha
    asl
    sta a_prep_row
    jsr map_reveal_slice
    pla
    tax
    inx
    cpx #6
    bne -
    jmp map_position
map_reveal_slice:
    lda a_prep_row
    lsr
    cmp #6
    bcc +
    rts
+
    sta map_row
    ldx a_target
    lda a_anchor_y,x
    lsr
    lsr
    clc
    adc map_row
    sta map_row
    lda a_anchor_y,x
    clc
    adc #17
    lsr
    lsr
    cmp map_row
    bcs +
    rts
+
    lda a_anchor_x,x
    lsr
    lsr
    sta map_col
    lda a_anchor_x,x
    clc
    adc #31
    lsr
    lsr
    sta map_limit
    lda map_row
    asl
    asl
    sta map_index
reveal_bits:
    lda map_col
    and #7
    tay
    lda map_col
    lsr
    lsr
    lsr
    ora map_index
    tax
    lda map_known,x
    ora pixel_bits,y
    sta map_known,x
    inc map_col
    lda map_limit
    cmp map_col
    bcs reveal_bits
    ldy map_row
    lda bitmap_row_lo+4,y
    clc
    adc #16
    sta dstptr
    lda bitmap_row_hi+4,y
    adc #1
    sta dstptr+1
    ldx map_index
!for i,0,3 {
    lda map_known+i,x
    and map_terrain+i,x
    ldy #8*i
    sta (dstptr),y
}
reveal_end:
    rts

; Reuse two sprite slots below the split. Both X coordinates are >255.
map_position:
    lda a_x
    clc
    adc #1
    lsr
    lsr
    sta map_mx
    lda a_y
    clc
    adc #1
    lsr
    lsr
    sta map_my
    lda coarse_x
    lsr
    lsr
    sta map_vx
    lda coarse_y
    lsr
    lsr
    sta map_vy
    rts
map_sprites:
    lda #$1d
    sta $43fe
    lda #$1e
    sta $43ff
    lda #7
    sta $d02d
    lda #3
    sta $d02e
    lda map_mx
    clc
    adc #38
    sta $d00c
    lda map_my
    clc
    adc #212
    sta $d00d
    lda map_vx
    clc
    adc #40
    sta $d00e
    lda map_vy
    clc
    adc #214
    sta $d00f
    lda mouse_msb
    ora #$c0
    sta $d010
    lda #$c1
    sta $d015
    rts

; Expand the immutable plan at one pixel per world cell. The paused
; camera lends us its +2 pixel font ($5800) and frozen strip ($c000).
; Back up, mask and publish one 128-byte row per tick. Flip the font and
; all center colors together to avoid displaying intermediate glyphs.
map_frame:
    lda map_mode
    cmp #1
    bne +
    rts
+
    ldx map_line
    cmp #2
    bne map_draw
    cpx #0
    bne +
    lda #0
    sta s_phase_back
    jsr map_colors
    ldx #0
+
    jsr a_restore_row
    dex
    cpx #16
    bcc +
    jmp map_advance
+
    jsr map_pointers
    ldy #127
-
    lda (a_second),y
    sta (a_first),y
    dey
    bpl -
    jmp map_advance
map_draw:
    lda screen_lo,x
    sec
    sbc #1
    sta dstptr
    lda screen_hi,x
    sbc #0
    sta dstptr+1
    lda dstptr
    sta srcptr
    lda dstptr+1
    clc
    adc #$94
    sta srcptr+1
    ldy #32
    lda #0
-
    sta (srcptr),y
    dey
    bpl -
    dex
    cpx #16
    bcc +
    jmp map_advance
+
    txa
    asl
    asl
    asl
    sta map_index
    asl
    ldy #9
-
    sta (dstptr),y
    clc
    adc #1
    iny
    cpy #25
    bcc -
    jsr map_pointers
    dec $01
    ldy #0
map_group:
    ldx map_index
    lda map_known,x
    sta map_upper
    lda map_known+4,x
    sta map_lower
    lda #4
    sta map_col
map_quad:
    lda #0
    asl map_upper
    rol
    asl map_upper
    rol
    tax
    jsr map_half
    lda #0
    asl map_lower
    rol
    asl map_lower
    rol
    tax
    jsr map_half
    dec map_col
    bne map_quad
    inc map_index
    cpy #128
    bcc map_group
    inc $01
    jmp map_advance

map_half:
!for i,0,3 {
    lda (a_first),y
    sta (a_second),y
    lda (a_pair),y
    and map_nibbles,x
    sta (a_first),y
    iny
}
    rts
map_nibbles: !byte 0,15,240,255

; X is a character row. Each of the three buffers is page aligned.
map_pointers:
    txa
    lsr
    tax
    lda #0
    ror
    sta a_first
    sta a_second
    sta a_pair
    txa
    ora #$58
    sta a_first+1
    txa
    ora #$c0
    sta a_second+1
    txa
    ora #>map_plan
    sta a_pair+1
    rts
map_colors:
    ldx #15
-
!for i,3,18 {
    sta $d800+i*40+12,x
}
    dex
    bpl -
    rts

map_advance:
    inc map_line
    lda map_line
    cmp #18
    bcc map_finished
    lda map_mode
    and #1
    sta map_mode
    beq map_finished
    lda #1
    sta s_phase_back
    lda #12
    jsr map_colors
    ; Stairs are permanent landmarks, visible only once discovered.
    ldx #1
-
    stx map_index
    ldy stair_byte,x
    lda map_known,y
    and stair_mask,x
    beq +
    lda stair_x,x
    sta map_col
    lda stair_y,x
    tay
    lda stair_color,x
    sta map_ink
    jsr map_marker
+
    ldx map_index
    dex
    bpl -
    ; Overlay the same gold diamond used below. Keep the stair glyph
    ; underneath, even when two landmarks share one map character.
    lda #29
    sta c_ptr_bank1
    lda #64
    sta grid_fx_pointer+1
    lda #7
    sta shot_color+1
    lda a_x
    clc
    adc #130
    sta actor_x+1
    lda a_y
    clc
    adc #73
    sta actor_y+1
    lda #2
    sta grid_fx_enable
map_finished:
    rts
map_marker:
    tya
    lsr
    tax
    inx
    lda screen_lo,x
    sta dstptr
    lda screen_hi,x
    sta dstptr+1
    lda map_col
    lsr
    clc
    adc #8
    tay
    lda dstptr+1
    clc
    adc #$94
    sta dstptr+1
    lda map_ink
    sta (dstptr),y
    rts
map_upper: !byte 0
map_lower: !byte 0
map_ink: !byte 0
stair_color: !byte 14,6
stair_x: !byte STAIR_UP & 31,STAIR_DOWN & 31
stair_y: !byte STAIR_UP >> 5,STAIR_DOWN >> 5
stair_byte: !byte STAIR_UP >> 3,STAIR_DOWN >> 3
stair_mask: !byte 128 >> (STAIR_UP & 7),128 >> (STAIR_DOWN & 7)
