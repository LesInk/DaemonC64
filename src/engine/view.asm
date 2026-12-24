; Both axes share the same twelve thresholds. Resolve the new view on a
; successful step, then reuse its origin through both phases of the pan.
view_axis:
    ldx #11
-
    cmp view_start,x
    bcs +
    dex
    bne -
+
    rts

; A = row-major view ID. Return X=0 for the shared camera reads.
set_view:
    ldx #0
-
    cmp #12
    bcc +
    sbc #12
    inx
    bne -
+
    tay
    lda view_x,y
    sta a_anchor_x
    lda view_y,x
    sta a_anchor_y
    ldx #0
    rts
