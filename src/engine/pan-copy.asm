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
    lax $6000,y
    sta $4400+(r+FIELD_ROW)*40+3+part*11,y
    lda a_palette,x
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

; Patch the high bytes outside the expensive full-copy frames. X is
; the first packed row for the next copy. No row spans a page: the
; longest horizontal sweep uses 12 + 33 of its 64 bytes.
pan_pages:
!for r,0,17 {
    lda a_strip_hi+r,x
!for part,0,2 {
    sta pan_loads[r*3+part]+1
}
}
    rts

; Low addresses repeat every four rows. Carry stays clear through
; both additions of 11, even for the final 64-byte slot in a page.
a_draw_strip:
    ldx a_strip_y
    clc
!for slot,0,3 {
    lda a_strip_lo+slot,x
    adc a_strip_x
!for part,0,2 {
    !if part { adc #11 }
!for r,0,17 {
    !if (r & 3) = slot { sta pan_loads[r*3+part] }
}
}
}
    jmp a_copy_strip
pan_copy_end:
