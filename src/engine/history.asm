; Banked RAM stores one 69-byte change mask per ordinary floor.
;   0..31 dead actor IDs, 32..49 visited camera views,
;   50..67 collected room supplies, 68 entrance supplies by X.
; Surviving monsters reset on travel. Preserve the generation RNG
; even for omitted actors and supplies so the rest of the floor repeats.
history: !fill 15*69,0
drop_cursor: !byte 0
log_floor: !fill 28,0
log_x: !fill 28,0
log_y: !fill 28,0
log_kind: !fill 28,0
log_level: !fill 28,0
history_end:
history_lo: !for i,0,14 { !byte <(history+69*i) }
history_hi: !for i,0,14 { !byte >(history+69*i) }
record_ptr = $3c ; a_strip is used only by the scripted tour
; Called between adventures. Clear the change masks and drop log only on an actual restart.
clear_history:
    ldx #0
    txa
-
!for i,0,3 { sta history+256*i,x }
    inx
    bne -
    ldx #0
-
    sta history+1024,x
    inx
    cpx #152
    bne -
    ldx #0
set_record:
    lda history_lo,x
    sta+1 record_ptr
    lda history_hi,x
    sta+1 record_ptr+1
    rts
; A = index in bit set, offset selected by caller. X is volatile.
history_bit:
    pha
    and #7
    tax
    pla
    lsr
    lsr
    lsr
    rts
history_actor:
    txa
    jsr history_bit
    tay
    lda (record_ptr),y
    and pixel_bits,x
    rts
remember_death:
    lda depth
    cmp #16
    beq history_done
    jsr history_actor
history_mark:
    lda (record_ptr),y
    ora pixel_bits,x
    sta (record_ptr),y
history_done:
    rts
remember_view:
    lda depth
    cmp #16
    beq history_done
    lda a_target
    jsr history_bit
    clc
    adc #32
    tay
    jmp history_mark

; A single-cell pickup is still in the knight's saved terrain.
; A 2x2 object already has its top-left corner in gx,gy.
remember_one:
    lda collect_plane
    and #1
    clc
    adc a_x
    sta gx
    lda collect_plane
    and #2
    lsr
    clc
    adc a_y
    sta gy
remember_pickup:
    lda depth
    cmp #16
    beq history_done
    lda gy
    cmp #5
    bcs room_pickup
    ; A random drop in the same column must not consume an untouched
    ; supply. Only the red potion is in row 3. The rest are in row 4.
    ldx gx
    cpx #8
    bcs history_done
    cpx #6
    bne +
    cmp #3
    bne history_done
    beq ++
+
    cmp #4
    bne history_done
++
    ldy #68
    jmp history_mark
room_pickup:
    sec
    sbc #1
    jsr view_axis
    cmp axis,x
    bne history_done
    lda view_row,x
    pha
    lda gx
    clc
    adc #3
    jsr view_axis
    cmp axis,x
    beq +
    pla
    rts
+
    stx gen_tile
    pla
    clc
    adc gen_tile
    jsr supply_bit
    jmp history_mark
supply_bit:
    jsr history_bit
    clc
    adc #50
    tay
    lda (record_ptr),y
    and pixel_bits,x
    rts

; Replay one previously visited view per tick after carving. Each
; rectangle uses the same reveal code as a normal camera transition.
recall_view:
    ldy recall_byte
-
    cpy #50
    bcs recalled
    lda (record_ptr),y
    beq recall_next
    ldx recall_bit
    and pixel_bits,x
    bne recall_one
    inx
    stx recall_bit
    cpx #8
    bcc -
recall_next:
    ldx #0
    stx recall_bit
    iny
    bne -
recall_one:
    sty recall_byte
    tya
    asl
    asl
    asl
    ora recall_bit
    sta a_target
    inc recall_bit
    cpx #7
    bne +
    inc recall_byte
    ldx #0
    stx recall_bit
+
    jmp map_init
recalled:
    jmp resume_drops
recall_byte: !byte 0
recall_bit: !byte 0
