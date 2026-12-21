; World codes 18..21 and 26/23/24/40 are four distinct quadrants.
; Address offsets point back to the top left, even on corner contact.
loot_dx: !byte 0,1,0,1,0,1,0,0,0
loot_dy: !byte 0,0,1,1,0,0,1,0,0
loot_code: !byte 0,26,32,33,34,35,18,36,37,38,39
loot_kind: !byte 2,3,4,5,7,8,9,10
loot_check:
    cmp #FIRE_TILE
    beq loot_return
    cmp #PORTAL_TILE
    bne +
    jmp use_portal
+
    jsr plain
    cmp #28
    beq use_stair
    cmp #29
    bne +
use_stair:
    inc on_stair
    ldx stair_lock
    bne loot_return
    ldx #1
    cmp #29
    beq stair_pending
    ldx #8
stair_pending:
    stx stair_cmd
    rts
+
    cmp #32
    bcc loot_large
    cmp #40
    beq sword_last
    tax
    lda loot_kind-32,x
    ora loot_rank
    jsr bag_add
    bcs loot_return
    lda #0
    ldy #0
    sta (srcptr),y
loot_return:
    rts
sword_last:
    lda #21
    ldx #1
    bne loot_offset
loot_large:
    cmp #18
    bcc loot_return
    cmp #27
    bcs loot_return
    ldx #6
    cmp #22
    bcc loot_offset
    ldx #1
loot_offset:
    pha
    txa
    ora loot_rank
    sta loot_type
    pla
    tax
    lda collect_plane
    sec
    sbc #>A_SAVED
    pha
    and #1
    clc
    adc a_x
    sec
    sbc loot_dx-18,x
    sta gx
    pla
    lsr
    clc
    adc a_y
    sec
    sbc loot_dy-18,x
    sta gy
    ; Validate before changing anything. A monster may still be standing
    ; on the far half. In that case leave the whole item until uncovered.
    lda #0
    sta loot_pass
loot_sweep:
    ldx #3
loot_piece:
    txa
    lsr
    clc
    adc gy
    sta g_tmp
    tay
    lda cache_lo,y
    sta dstptr
    lda cache_hi,y
    sta dstptr+1
    txa
    and #1
    clc
    adc gx
    tay
    sec
    sbc a_x
    cmp #2
    bcs loot_world
    sta loot_local
    lda g_tmp
    sec
    sbc a_y
    cmp #2
    bcs loot_world
    asl
    adc loot_local
    adc #>A_SAVED
    sta dstptr+1
    lda #0
    sta dstptr
    tay
loot_world:
    lda loot_pass
    bne loot_erase
    lda (dstptr),y
    stx loot_index
    jsr plain
    ldx loot_index
    cmp #18
    bcc loot_exit
    cmp #22
    bcc loot_valid
    cmp #23
    beq loot_valid
    cmp #24
    beq loot_valid
    cmp #26
    beq loot_valid
    cmp #40
    bne loot_exit
    beq loot_valid
loot_erase:
    lda #0
    sta (dstptr),y
loot_valid:
    dex
    bpl loot_piece
    lda loot_pass
    bne loot_redraw
    lda loot_type
    jsr bag_add
    bcs loot_exit
    inc loot_pass
    jmp loot_sweep
loot_redraw:
    lda gx
    sta a_left
    lda gy
    sta a_top
    lda #2
    sta a_width
    sta a_height
    jsr a_dirty
loot_exit:
    lda collect_plane
    sta srcptr+1
    lda #0
    sta srcptr
    rts
on_stair: !byte 0
stair_lock: !byte 0
loot_pass: !byte 0
loot_type: !byte 0
loot_local: !byte 0
loot_index: !byte 0

; Carry is set if all sixteen slots were occupied.
bag_add:
    ldx #0
-
    ldy bag,x
    beq +
    inx
    cpx #16
    bcc -
    rts
+
    sta bag,x
    clc
    rts

; Generator and player drops share the same quadrant encoding.
place_item:
    ldx gy
    ldy gx
    sta placed_tile
    lda cache_lo,x
    sta dstptr
    lda cache_hi,x
    sta dstptr+1
    lda placed_tile
    sta (dstptr),y
    cmp #160
    bcc place_normal
    and #15
    cmp #8
    bcs place_done
    lda placed_tile
    clc
    adc #1
    iny
    sta (dstptr),y
    tya
    ora #128
    tay
    lda placed_tile
    clc
    adc #3
    sta (dstptr),y
    dey
    sbc #0
    sta (dstptr),y
    rts
place_normal:
    cmp #18
    beq place_shield
    cmp #26
    bne place_done
    lda #23
    iny
    sta (dstptr),y
    tya
    ora #128
    tay
    lda #40
    sta (dstptr),y
    dey
    lda #24
    sta (dstptr),y
    rts
place_shield:
    iny
    lda #19
    sta (dstptr),y
    tya
    ora #128
    tay
    lda #21
    sta (dstptr),y
    dey
    lda #20
    sta (dstptr),y
place_done:
    rts
loot_end:
