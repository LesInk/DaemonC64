; Town is a modal overlay on the actual running dungeon. No map copy,
; regeneration or player repositioning is needed in either direction.
FIRE_TILE = 60
PORTAL_TILE = 61
scrolls: !byte 2
scroll_held: !byte 0
scroll_edge: !byte 0
skip_step: !byte 0
return_glow: !byte 0
portal_live: !byte 0
portal_trip: !byte 0
portal_age: !byte 0
portal_col: !byte 0
portal_row: !byte 0
portal_plane: !byte 0
portal_dir: !byte 0
portal_dx: !byte 2,0,-1,0
portal_dy: !byte 0,2,0,-1

; No clock changes on arrival, even on a blocked movement attempt.
; Leave a_play on its last completed tick so no flash expiry is lost.
arrival_step:
    lda #0
    sta a_queue
    sta a_tick
    sta skip_step
    jsr return_animation
    jsr portal_animate
    jsr walk_step
    lda game_started
    beq +
    lda #0
    sta return_glow
    inc skip_step
+
    jmp a_publish

; Queue a shrinking portal over its actual entry quadrant. The world
; and the four saved tiles are untouched. A step can interrupt it.
return_animation:
    lda return_glow
    beq glow_done
    dec return_glow
    lda portal_col
    sta a_left
    lda portal_row
    sta a_top
    jsr ground_dirty
    lda return_glow
    beq glow_done
    ldx a_queue
    beq glow_done
    lda #PORTAL_TILE
    sta $027f,x
    lda return_glow
    and #12
    asl
    tay
    ldx #0
-
    lda closing_gate,y
    sta $4800+239*8,x
    iny
    inx
    cpx #8
    bcc -
glow_done:
    rts
closing_gate:
    !byte 0,0,0,$18,$18,0,0,0
    !byte 0,0,$18,$24,$24,$18,0,0
    !byte 0,$18,$24,$5a,$5a,$24,$18,0
field_tick:
    jsr portal_input
    lda depth
    cmp #DEPTH_COUNT
    beq +
    rts
+
    jmp furnace_tick
portal_input:
    lda scroll_edge
    beq portal_animate
    lda return_glow
    bne portal_error
    lda scrolls
    beq portal_error
    lda portal_live
    bne portal_error
    ; Only spend a scroll if there is a clear step into the gate.
    ; Test both cells of each candidate leading edge, east first.
    lda #0
    sta portal_dir
portal_try:
    ldx portal_dir
    lda portal_dx,x
    clc
    adc a_x
    sta portal_col
    tay
    lda portal_dy,x
    clc
    adc a_y
    sta portal_row
    tax
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    lda (srcptr),y
    bne portal_next
    lda portal_dir
    and #1
    beq +
    iny
    bne ++
+
    tya
    ora #128
    tay
++
    lda (srcptr),y
    beq portal_place
portal_next:
    inc portal_dir
    lda portal_dir
    cmp #4
    bcc portal_try
portal_error:
    jmp deny
portal_place:
    ldy portal_col
    lda #PORTAL_TILE
    sta (srcptr),y
    sty a_left
    lda portal_row
    sta a_top
    dec scrolls
    jsr scroll_digit
    lda #1
    sta portal_live
    lda #$ff
    sta portal_age
    jsr ground_dirty
portal_animate:
    lda portal_live
    beq portal_done
    inc portal_age
    lda portal_age
    and #7
    bne +
    lda portal_age
    and #8
    sta portal_age_mask
    ldx #7
-
    txa
    ora portal_age_mask
    tay
    lda gate_swirl,y
    sta $4800+239*8,x
    dex
    bpl -
+
portal_done:
    rts
portal_age_mask: !byte 0
gate_swirl: !byte $18,$3c,$66,$db,$db,$66,$3c,$18
    !byte $18,$24,$52,$a9,$95,$4a,$24,$18

; The tile is now in the knight's underlay. On return, shrink its
; outline in the return overlay, then restore the normal character.
use_portal:
    lda #1
    sta portal_trip
    lda collect_plane
    sta portal_plane
    lda #2
    sta stair_cmd
    rts
town_return:
    lda #0
    sta game_started
    sta queued_drinks
    lda portal_trip
    beq portal_done
    lda portal_plane
    sta srcptr+1
    lda #0
    sta srcptr
    tay
    sta (srcptr),y
    sta portal_live
    sta portal_trip
    lda #12
    sta return_glow
    rts
ground_dirty:
    lda #0
    sta red_bit
    lda #1
    sta a_width
    sta a_height
    jmp a_dirty_rect

buy_scroll:
    lda scrolls
    cmp #4
    bcs portal_error_shop
    lda #3
    jsr can_pay
    bcc portal_error_shop
    inc scrolls
    jsr scroll_digit
    lda #3
    jmp pay
portal_error_shop:
    jmp deny

; The two free cells left of the mana orb hold a cyan parchment and count.
scroll_digit:
    lda #$30
    sta HUD_SCREEN+105
    lda #$10
    sta HUD_SCREEN+106
    ldx scrolls
    ldy digit_index,x
    ldx #0
-
    lda numbers,y
    sta HUD_BITMAP+850,x
    iny
    inx
    cpx #5
    bne -
    ldx #7
-
    lda parchment,x
    sta HUD_BITMAP+840,x
    dex
    bpl -
    rts
parchment: !byte $7e,$a5,$bc,$44,$5c,$44,$fa,$7c
