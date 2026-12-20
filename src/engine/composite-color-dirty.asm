; Input A = color-record number (0..7), not actor/item instance index.
; A world mutation marks that record in every cached layout, including the
; physical program. Dirty metadata does NOT modify its executable bytes.
c_mark_color_record:
    tay
    lda bit_masks,y
    ldx #5
c_mark_color_loop:
    ora c_tag_dirty,x
    sta c_tag_dirty,x
    lda bit_masks,y
    dex
    bpl c_mark_color_loop
    rts

; Called only after a record is fully repaired in a private program.
c_clear_color_record:
    ldx c_record
    lda bit_masks,x
    eor #255
    ldx c_color_back
    and c_tag_dirty,x
    sta c_tag_dirty,x
    rts
