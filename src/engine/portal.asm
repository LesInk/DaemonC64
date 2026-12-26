; Town is a modal overlay on the actual running dungeon. No map copy,
; regeneration or player repositioning is needed in either direction.
FIRE_TILE = 60
PORTAL_TILE = 61
scroll_held: !byte 0
scroll_edge: !byte 0
skip_step: !byte 0
return_glow: !byte 0
portal_live: !byte 0
portal_trip: !byte 0
portal_age: !byte 0
portal_col: !byte 0
portal_row: !byte 0
portal_dir: !byte 0
portal_dx: !byte 2,0,-2,0
portal_dy: !byte 0,2,0,-2

; Leave expiry clocks still during arrival. Overlay the shrinking gate
; only in the draw queue. Any first step restores the world immediately.
arrival_step:
    lda #0
    sta a_queue
    sta a_tick
    sta skip_step
    jsr portal_animate
    jsr walk_step
    lda game_started
    beq +
    inc skip_step
+
    lda return_glow
    beq arrival_done
    jsr gate_location
    jsr box_dirty
    lda game_started
    bne glow_end
    dec return_glow
    beq arrival_done
    lda a_queue
    cmp #4
    bne arrival_done
    ldx #3
-
    ; Arrival overlays go straight to the prepared glyph/ink queue.
    lda a_single+PORTAL_TILE,x
    sta $0280,x
    lda a_tint+PORTAL_TILE,x
    sta $02c0,x
    dex
    bpl -
    ldy #64
    lda return_glow
    cmp #6
    bcc +
    ldy #0
+
    jsr gate_frame
    jmp arrival_done
glow_end:
    lda #0
    sta return_glow
arrival_done:
    jmp a_publish
gate_location:
    lda portal_col
    sta gx
    lda portal_row
    sta gy
    rts
field_tick:
    jsr elite_glow
    jsr check_blasts
    jsr portal_input
    lda depth
    cmp #DEPTH_COUNT
    bne +
    jsr boss_cues
+
    jmp furnace_tick
portal_input:
    lda scroll_edge
    beq portal_animate
    lda scrolls
    beq portal_error
    lda portal_live
    bne portal_error
    ; Only spend a scroll when a complete empty 2x2 fits beside us.
    lda #0
    sta portal_dir
portal_try:
    ldx portal_dir
    lda portal_dx,x
    clc
    adc a_x
    sta gx
    lda portal_dy,x
    clc
    adc a_y
    sta gy
    jsr box_free
    beq portal_place
    inc portal_dir
    lda portal_dir
    cmp #4
    bcc portal_try
portal_error:
    jmp deny
portal_place:
    ldy gx
    sty portal_col
    lda gy
    sta portal_row
    lda #PORTAL_TILE
    sta (dstptr),y
    iny
    lda #PORTAL_TILE+1
    sta (dstptr),y
    tya
    ora #128
    tay
    lda #PORTAL_TILE+3
    sta (dstptr),y
    dey
    lda #PORTAL_TILE+2
    sta (dstptr),y
    dec scrolls
    jsr scroll_digit
    lda #1
    sta portal_live
    lda #$ff
    sta portal_age
    jsr box_dirty
portal_animate:
    lda portal_live
    beq portal_done
    inc portal_age
    lda portal_age
    and #7
    bne portal_done
    lda portal_age
    and #8
    asl
    asl
    tay
gate_frame:
    ldx #0
-
    lda $4800+172*8,y
    sta $4800+168*8,x
    iny
    inx
    cpx #32
    bcc -
portal_done:
    rts
use_portal:
    lda #1
    sta portal_trip
    lda #2
    sta stair_cmd
    rts
town_return:
    lda #0
    sta game_started
    sta queued_drinks
    lda portal_trip
    beq portal_done
    sta box_pass
    jsr gate_location
    jsr scan_box
    lda #0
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
    lda scroll_price
    jsr can_pay
    bcc portal_error_shop
    inc scrolls
    jsr scroll_digit
    lda scroll_price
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
