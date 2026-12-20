; The 8x8 core keeps its two central lanes and the three spawn pads.
; Encoded cuts are Y:X in nibbles. Each profile uses up to 15 cuts
; outside those pads. Leave the two stair landings square and clear.
cut_room:
    lda room_style
    beq room_done
    lda gen_n
    beq room_done
    cmp #143
    beq room_done
    lda room_style
    asl
    asl
    asl
    asl
    tay
cut_next:
    lda cuts,y
    bmi room_done
    sta cut_x
    lsr
    lsr
    lsr
    lsr
    clc
    adc cy
    sec
    sbc #4
    tax
    lda cache_lo,x
    clc
    adc gx
    sta dstptr
    lda cache_hi,x
    sta dstptr+1
    sty cut_index
    lda cut_x
    and #7
    tay
    lda #1
    sta (dstptr),y
    ldy cut_index
    iny
    bne cut_next
room_done:
    rts
cut_index: !byte 0
cut_x: !byte 0
cuts:
    !fill 16,255
    ; Keep: square piers and bays.
    !byte $15,$16,$25,$26,$20,$60,$70,$71
    !fill 8,255
    ; Nest: round shoulders, open centre.
    !byte $00,$01,$10,$06,$07,$17,$50,$60,$70,$71,$72
    !fill 5,255
    ; Mine: northern side galleries.
    !byte $00,$10,$20,$05,$06,$07,$15,$16,$17,$25,$26,$27,$50,$60,$70,255
    ; Tomb: niches in opposing walls.
    !byte $00,$10,$06,$16,$26,$50,$60,$70,$71,$72,$20
    !fill 5,255
    ; Maze: alternating baffles.
    !byte $05,$15,$25,$26,$27,$50,$60,$70,$71,$72
    !fill 6,255
    ; Hive: a notched eastern lobe.
    !byte $00,$01,$02,$10,$16,$17,$26,$27,$70,$71
    !fill 6,255
    ; Rift: open east-west channels, narrow north-south mouths.
    !byte $00,$01,$02,$05,$06,$07,$17,$27,$70,$71,$72,$50,$60
    !fill 3,255
; Sample the corresponding eight widths for each doorway. Values of
; eight merge sites. A separate link mask controls the density of loops.
doors:
    !byte 2,3,4,8,3,4,8,8
    !byte 4,4,4,4,4,4,8,8
    !byte 3,3,3,4,4,5,6,6
    !byte 2,2,2,3,3,3,4,4
    !byte 3,3,4,4,3,3,4,4
    !byte 2,2,2,2,2,3,3,4
    !byte 4,4,5,5,6,6,7,7
    !byte 3,3,4,4,8,8,8,8
link_mask: !byte 3,7,3,1,3,1,7,3
