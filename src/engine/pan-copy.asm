; The VIC fetches character and color RAM one row at a time. Stay behind
; it: start with pairs of rows, then triples once the beam has pulled
; ahead. Each band copies 3 columns per iteration for 11 iterations.
; The extra column lets horizontal fine scroll expose either edge.
;
; These are ordinary RAM instructions. Record their operand addresses
; at assembly time so a change in band size cannot misdirect a patch.
; Only the main thread patches or executes them. The IRQ never does.
!set pan_loads = []
!macro copy_band .first, .height {
    ldy #10
.again:
!for r,.first,.first+.height-1 {
!for part,0,2 {
    !set pan_loads = pan_loads + [*+1]
    lda $6000,y
    sta $4400+(r+FIELD_ROW)*40+3+part*11,y
    lda $6400,y
    sta $d800+(r+FIELD_ROW)*40+3+part*11,y
}
}
    dey
    bpl .again
    !if (>*) != (>.again) { !error "Pan loop crosses page" }
}

a_copy_strip:
    +copy_band 0,2
    +copy_band 2,2
    +copy_band 4,2
    jmp pan_middle
    !align 255,0
pan_middle:
    +copy_band 6,3
    +copy_band 9,3
    jmp pan_last
    !align 255,0
pan_last:
    +copy_band 12,3
    +copy_band 15,3
    rts
!if len(pan_loads) != 54 { !error "Incomplete pan kernel" }

; Both sources have the same low byte and stay within one page.
; See pan-rows.asm for the layout and overflow rows.
strip_pointers:
    jsr strip_index
    lda a_strip_lo,x
    sta dstptr
    sta map_a
    lda a_strip_hi,x
    sta dstptr+1
    lda a_strip_ink,x
    sta map_a+1
    rts

; Select all eighteen source pages on the lighter preparation or
; edge frame. Each of the three 11-cell groups has the same four
; instructions. Y advances to the next pair of source operands.
pan_pages:
    jsr strip_index
    stx first_source
    ldy #0
patch_group:
!for r,0,17 {
    lda a_strip_hi+r,x
    sta pan_loads[r*3]+1,y
    lda a_strip_ink+r,x
    sta pan_loads[r*3]+7,y
}
    tya
    clc
    adc #12
    tay
    cpy #36
    beq +
    jmp patch_group
+
    rts

first_source: !byte 0
a_draw_strip:
    ldx first_source
    clc
!for slot,0,6 {
    lda a_strip_lo+slot,x
    adc a_strip_x
!for part,0,2 {
    !if part { adc #11 }
!for r,0,17 {
    !if (r % 7) = slot {
        sta pan_loads[r*3+part]
        sta pan_loads[r*3+part]+6
    }
}
}
}
    jmp a_copy_strip
pan_copy_end:
