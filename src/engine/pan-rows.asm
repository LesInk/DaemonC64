; All row offsets repeat after seven rows so the copy loop patches
; several rows at once. Horizontal groups fit five wide rows on a
; page. The last two slots reuse offsets 96 and 144 on their own
; page. Vertical groups fit seven narrow rows per page.
;
; The extra page pair is shared by horizontal rows 12/13 and vertical
; rows 28/29. Only the unused bytes $4c60-$4cbc of the playfield font
; and $7f60-$7fbc between these tables can be touched. Leave $7fff
; reserved for the VIC idle fetch.
a_strip_lo:
!for r,0,17 { !byte [0,48,96,144,192,96,144][r % 7] }
!for r,0,29 { !byte ((r+3) % 7)*33 }
a_strip_hi:
    !byte $60,$60,$60,$60,$60,$63,$63
    !byte $61,$61,$61,$61,$61,$4c,$4c
    !byte $62,$62,$62,$62
!for r,0,27 { !byte $60+r/7 }
    !byte $4c,$4c
    !if * > $7f60 { !error "Pan pointers overlap extra color rows" }
    * = $7fbd
a_strip_ink:
    !byte $64,$64,$64,$64,$64,$67,$67
    !byte $65,$65,$65,$65,$65,$7f,$7f
    !byte $66,$66,$66,$66
!for r,0,27 { !byte $64+r/7 }
    !byte $7f,$7f
    ; X plus a row number may reach the last of 48 strip rows.
    ; The offset from the high table to the ink table must fit in X.
    !if (>a_strip_hi) != (>(a_strip_ink+47)) { !error "Strip page addressing changed" }
strip_index:
    lda a_vertical_pan
    beq +
    txa
    clc
    adc #18
    tax
+
    rts
