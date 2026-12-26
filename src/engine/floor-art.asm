; Full rows and camera preparation use exactly the same decoder.
; dstptr and map_a point to a pair of glyph/color destinations.
draw_ground:
    lda (srcptr),y
    bmi draw_item
    tax
    lda a_single,x
    sta (dstptr),y
    lda a_tint,x
draw_ink:
    sta (map_a),y
    dey
    bpl draw_ground
    rts
draw_item:
    ; Rows run right to left. Write both halves in one pass whenever
    ; both are visible. Dense treasure piles stay cheap during redraws.
    cmp #208
    bcc single_half
    cpy #0
    beq single_half
    tax
    dey
    lda (srcptr),y
    bpl hidden_left
    pha
    lda a_tint,x
    sta (map_a),y
    iny
    sta (map_a),y
    pla
    tax
    lda a_single,x
    tax
    inx
    txa
    sta (dstptr),y
    dey
    dex
    txa
    sta (dstptr),y
    dey
    bpl draw_ground
    rts
hidden_left:
    iny
    txa
single_half:
    jsr floor_art
    pha
    txa
    sta (dstptr),y
    pla
    jmp draw_ink

; Resolve a single visible half of an equipment row.
; Input A = world tile at (srcptr),Y. Output X = final screen code,
; A = rarity ink, Y unchanged. No bag record or item limit is needed.
; The adjacent half may be outside the viewport or under a creature.
floor_art:
    sty art_col
    cmp #208
    bcs art_right
    tax
    lda a_single,x
    pha
    iny
    lda (srcptr),y
    bmi +
    jsr covered_tile
+
    tax
    lda a_tint,x
    sta art_color
    pla
    tax
    lda art_color
    ldy art_col
    rts
art_right:
    tax
    lda a_tint,x
    sta art_color
    ; If a clipped right half is the first column, its left half
    ; still lies in this 128-byte world row. Never wrap Y to $ff.
    cpy #0
    bne +
    lda srcptr
    and #127
    beq art_empty
    dec srcptr
    jsr art_left
    inc srcptr
    jmp art_finish
+
    dey
    jsr art_left
art_finish:
    tax
    ldy art_col
    lda a_single,x
    tax
    inx
    lda art_color
    rts
art_empty:
    ldx #0
    txa
    rts
art_left:
    lda (srcptr),y
    bpl covered_tile
    rts

; The neighboring world tile is temporarily occupied. Find the
; underlay without mutating the actor, its row chain or the item.
; Codes 4 and 5 are shared legs, so check the knight before the
; enemy chain. The last five 3x3 planes use one slot per eight IDs.
covered_tile:
    cmp #26
    bcs art_missing
    tax
    lda cover_plane,x
    sta art_plane
    tya
    clc
    adc srcptr
    and #127
    sta art_x
    tya
    clc
    adc srcptr
    asl
    lda srcptr+1
    rol
    sec
    sbc tile_offset,x
    tay
    cpx #6
    bcs art_enemy
    cpy a_y
    bne art_enemy
    lda art_x
    sec
    sbc a_x
    cmp #2
    bcs art_enemy
    ldx #0
    beq art_found
art_enemy:
    ldx row_heads,y
    beq art_missing
-
    lda art_x
    sec
    sbc a_x,x
    cmp a_size,x
    bcc art_found
    lda actor_next,x
    tax
    bne -
art_missing:
    lda #0
    rts
art_found:
    lda art_plane
    cmp #4
    bcs art_large
    adc #>A_SAVED
    sta a_pair+1
    lda #0
    sta a_pair
    txa
    tay
    lda (a_pair),y
    rts
art_large:
    sec
    sbc #4
    asl
    asl
    asl
    asl
    asl
    sta art_plane
    txa
    lsr
    lsr
    lsr
    ora art_plane
    tax
    lda $f800,x
    rts
art_col: !byte 0
art_color: !byte 0
art_x: !byte 0
art_plane: !byte 0
cover_plane: !byte 0,0,0,1,2,3,0,0,1,0,1,2,3,4,5,6,8,0,0,0,0,0,0,0,0,7
tile_offset: !byte 0,0,0,0,1,1,0,0,0,0,0,0,1,1,1,2,2,0,0,0,0,0,0,0,0,2

; Resolve gear while its world coordinates are still available. Store
; the rarity ink and return the glyph for the same queue as actor art.
queue_gear:
    stx queue_slot
    jsr floor_art
    ldy queue_slot
    sta $02c0,y
    txa
    ldx queue_slot
    ldy art_col
    rts
queue_slot: !byte 0
