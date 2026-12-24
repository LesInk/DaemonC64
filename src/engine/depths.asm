; One generated floor is resident. The shop suspends the first floor.
; Both stair tiles and keyboard edges feed the same transition here.
DEPTH_COUNT = 16
depth: !byte 1
ascending: !byte 0
stair_cmd: !byte 0
travel_edge: !byte 0
travel_held: !byte 0
campaign: !word 1
family: !byte 0,0,0
tactic: !byte 0,1,2
room_style: !byte 0

; PA5 selects the C64 + and - keys. Reject PB0 grounded outside
; this row by the mouse. The released sample also rejects PB3 noise.
scan_depth:
    lda $dc01
    and #9
    sta travel_edge
    lda #$df
    sta $dc00
travel_sample:
    lda $dc01
    eor #255
    and travel_edge
    ldx #$ff
    stx $dc00
travel_release:
    and $dc01
    tax
    eor travel_held
    stx travel_held
    and travel_held
!if DEVELOPMENT = 0 {
    ; Stair and portal commands are independent of the test keys.
    ldx panel
    cpx #6
    beq +
    lda #0
+
}
    sta travel_edge
    rts

depth_input:
    lda a_mode
    ora map_mode
    ora generating
    ora repaint
    bne no_travel
    lda stair_cmd
    ora travel_edge
    beq no_travel
    ldx #0
    stx stair_cmd
    ldy panel
    beq travel_play
    cpy #6
    bne no_travel
    cmp #1
    beq town_down
no_travel:
    rts
town_down:
    jmp leave_town
travel_play:
    cmp #2
    bne +
    jmp visit_town
+
    cmp #1
    beq descend
    cmp #8
    bne no_travel
    lda depth
    cmp #1
    bne +
    jmp visit_town
+
    dec depth
    inx
    bne travel_start
descend:
    lda depth
    cmp #DEPTH_COUNT
    bcc +
    jmp deny
+
    inc depth
travel_start:
    stx ascending
    jsr dungeon_score
    jsr clear_harm
    lda #0
    sta walk_auto
    sta walk_cast
    sta mouse_fire
    sta game_started
    sta player_flash
    sta invincible
    sta queued_drinks
    sta a_play
    sta a_play+1
    lda #1
    sta a_cursor
    sta must_generate
    lda #19
    sta repaint
    rts

; Each chapter permutes the three independent columns of the bestiary.
; Keep a stable layout when revisiting a depth within this campaign.
floor_setup:
    jsr reset_floor_events
    lda depth
    sec
    sbc #1
    tax
    lsr
    lsr
    sta harm_band
    lda elite_schedule,x
    sta elite_slot
    cpx #15
    beq +
    dec $01
    jsr set_record
    inc $01
+
    txa
    and #7
    sta family
    sta room_style
    txa
    lsr
    lsr
    lsr
    sta g_tmp
    clc
    adc family
    and #7
    sta family+1
    adc g_tmp
    adc g_tmp
    and #7
    sta family+2
    lda town_ready
    ora restore_seed
    beq first_seed
    lda #0
    sta restore_seed
    lda campaign
    sta seed
    lda campaign+1
    eor depth
    eor #1
    sta seed+1
    ora seed
    bne first_seed
    inc seed
first_seed:
    rts

; During the first three carving ticks install one species per tick.
; The three columns have 1/2/8 unique tiles. The knight shares the
; two lower tiles of medium enemies. Attack slots use codes 240..255.
species:
    lsr
    tax
    lda family,x
    ora #>depth_art
    sta srcptr+1
    lda #0
    sta srcptr
    txa
    clc
    adc #251
    tay
    lda (srcptr),y
    sta tactic,x
    txa
    clc
    adc #248
    tay
    lda (srcptr),y
    sta species_ink
    ldy tile_last,x
-
    lda species_ink
    sta a_tint,y
    sta a_tint+64,y
    sta a_tint+96,y
    dey
    tya
    cmp tile_before,x
    bne -
    cpx #2
    bne +
    lda species_ink
    sta a_tint+25
    lda #1
    sta a_tint+121
    lda #8
    sta a_tint+77
    lda #7
    sta a_tint+89
+
    lda name_offset,x
    sta dstptr
    lda name_page,x
    sta dstptr+1
    lda srcptr
    clc
    adc name_source,x
    sta srcptr
    ldy #7
-
    lda (srcptr),y
    sta (dstptr),y
    dey
    bpl -
    iny
    sty srcptr
    ldy art_last,x
-
    lda (srcptr),y
    sta $4800+102*8,y
    dey
    tya
    cmp art_before,x
    bne -
    ldy pose_last,x
-
    lda (srcptr),y
    sta $4800+240*8-88,y
    dey
    tya
    cmp pose_before,x
    bne -
    cpx #0
    bne species_done
    ; The small creature's page also holds the architecture.
    ldy #254
    lda (srcptr),y
    sta a_tint+1
    ldy #247
-
    lda (srcptr),y
    sta $4800+97*8-240,y
    dey
    tya
    cmp #239
    bne -
species_done:
    rts
species_ink: !byte 0
tile_before: !byte 5,6,8
tile_last: !byte 6,8,16
art_before: !byte 255,7,23
art_last: !byte 7,23,87
pose_before: !byte 87,95,159
pose_last: !byte 95,159,215
name_source: !byte 216,224,232
name_offset = hud_text_lo+12
name_page = hud_text_hi+12

; Patch the shared title template. Closing a sheet or the map must
; restore the same depth and style even when a tooltip is active.
stamp_depth:
    lda depth
    ldx #48
-
    cmp #10
    bcc +
    sbc #10
    inx
    bne -
+
    stx title+21
    adc #48
    sta title+22
    lda #32
    sta title+23
    sta title+28
    lda room_style
    ldx depth
    cpx #DEPTH_COUNT
    bne +
    lda #8
+
    asl
    asl
    tax
    ldy #0
-
    lda room_names,x
    sta title+24,y
    inx
    iny
    tya
    cmp #4
    bne -
    jmp floor_badge
room_names: !scr "cave","keep","nest","mine","tomb","maze","hive","rift","lair"
