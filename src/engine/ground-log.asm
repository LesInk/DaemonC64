; Keep the 28 most recent pieces left on any ordinary floor. These
; are only return records. They never limit live monster drops.
; Five byte planes let us retire a picked-up item by clearing its floor.
remember_drop:
    lda depth
    cmp #16
    beq log_done
    ldx drop_cursor
    sta log_floor,x
    lda gx
    sta log_x,x
    lda gy
    sta log_y,x
    lda placed_tile
    sta log_kind,x
    lda gear_level
    sta log_level,x
    inx
    cpx #28
    bcc +
    ldx #0
+
    stx drop_cursor
log_done:
    rts
forget_drop:
    ldx #27
-
    lda log_floor,x
    cmp depth
    bne +
    lda log_x,x
    cmp gx
    bne +
    lda log_y,x
    cmp gy
    bne +
    lda #0
    sta log_floor,x
    rts
+
    dex
    bpl -
    rts

; Only replay after population. Never overwrite another piece of
; equipment, stairs, an arrival square, or a living monster.
resume_drops:
    ldx log_index
-
    dex
    bmi resume_done
    lda log_floor,x
    cmp depth
    bne -
    stx log_index
    lda log_x,x
    sta gx
    lda log_y,x
    sta gy
    jsr box_free
    beq +
    ; The original cell may now have its initial occupant back.
    ; Search the four adjoining patches for an unobstructed home.
    ldx #3
-
    stx log_side
    ldy log_index
    lda log_x,y
    clc
    adc portal_dx,x
    sta gx
    lda log_y,y
    clc
    adc portal_dy,x
    sta gy
    jsr box_free
    beq +
    ldx log_side
    dex
    bpl -
    rts
+
    ldx log_index
    lda gx
    sta log_x,x
    lda gy
    sta log_y,x
    lda log_level,x
    sta gear_level
    lda log_kind,x
    jmp place_item
resume_done:
    lda #5
    sta generating
    rts
log_index: !byte 0
log_side: !byte 0
