; Floor sixteen is a single arena. ID 255 supplies a real center,
; health and footprint for aiming and melee, but never enters the mobile
; row chains. Its 16 cells are solid, individually drawn world IDs.
BOSS_X = 17
BOSS_Y = 7
BOSS_ID = 255
BOSS_HP = 160
victory: !byte 0
blast_clock: !byte 0
fire_clock: !byte 0
fire_wave: !byte 0
reset_floor_events:
    lda #1
    sta a_size+BOSS_ID
    sta boss_phase
    lda #0
    sta phase_rest
    sta attack_number
    sta eruption
    sta ember_life
    sta fire_delay
    jsr clear_blasts
    sta extra_rays
    sta portal_live
    sta portal_trip
    sta victory
    sta fire_wave
    sta fire_clock
    sta chill
    sta ember_count
    sta return_glow
    sta skip_step
    lda #HALF_SECOND*2
    sta blast_clock
    rts

; Share the three species uploads and the normal plan builder. Split
; the open floor into shallow strips to keep each carve within one tick.
carve_arena:
    lda #2
    sta gx
    lda #29
    sta gw
    lda gen_n
    clc
    adc #2
    sta gy
    lda #2
    sta gh
    jsr carve
    inc gen_n
    inc gen_n
    lda gen_n
    cmp #14
    bcc +
    jmp gen_stage
+
    rts

; Distribute guards across the normal 255-slot turn cycle, rather than
; giving the whole guard a simultaneous turn. No overlap at spawn.
guard_id: !byte 0,1,28,49,68,92,114,134,153,181,204,226,247
guard_x:  !byte 5,12,10,24,20,14,26,23,20,11,27,16,15
guard_y:  !byte 5, 4,10, 3, 3, 8,11, 8,12,13, 8,13, 3
populate_arena:
    ldy gen_n
    cpy #13
    bcs arena_finish
    inc gen_n
    lda guard_x,y
    sta gx
    lda guard_y,y
    sta gy
    ldx guard_id,y
    jmp spawn_actor
arena_finish:
    lda #BOSS_X
    sta a_x+BOSS_ID
    lda #BOSS_Y
    sta a_y+BOSS_ID
    lda #4
    sta a_size+BOSS_ID
    lda #BOSS_HP
    sta enemy_hp+BOSS_ID
    ; Each column uses four consecutive rows of the 4x4 footprint.
    ; The tile IDs are 44..59, so no addition can carry into the next.
    ldx #3
-
    txa
    clc
    adc #44
!for row,0,3 {
    !if row > 0 { adc #4 }
    sta $8000+(BOSS_Y+row)*128+BOSS_X,x
}
    dex
    bpl -
    lda #22
    sta $8605
    lda #27
    sta $8389
    jmp mark_stairs

; Keep the old arrival corners (3,3) and (122,122) inside the
; footprint. IDs alternate up/down so all four quarters agree.
stamp_stairs:
    lda #28
    sta $8102
    lda #32
    sta $8103
    lda #34
    sta $8182
    lda #36
    sta $8183
    lda depth
    cmp #DEPTH_COUNT
    beq +
    lda #29
    sta $bcf9
    lda #33
    sta $bcfa
    lda #35
    sta $bd79
    lda #37
    sta $bd7a
+
    rts

; Preserve Y for spread velocity. Arrows are directional, spell
; sprites use two high-resolution shapes in unused font slots.
missile_sprite:
    lda cast_type
    cmp #2
    bcc arrow_art
    sty g_tmp
    tay
    lda spell_art-2,y
    ldy g_tmp
    jmp store_missile
arrow_art:
    tya
    ora #64
store_missile:
    sta shot_art,x
    rts
spell_art: !byte $33,$34,$34,$33
hostile_art: !byte $cd,$ce,$ce,$cf

!source "src/engine/cindermaw.asm"

; Ignite one bare cell per tick. Two staggered rings leave lanes to
; dodge the heavy bolt. Extinguish in order after three active seconds.
; Flames never overwrite a creature, dropped gear, stairs or a portal.
fire_x: !byte 14,15,16,17,18,19,20,21,22,23,14,14,23,23,16,21
fire_y: !byte  6, 5, 5, 5,12,12, 5, 5, 5, 6, 8,10, 8,10,12,12
flame_art:
    !byte $08,$18,$5a,$7e,$f7,$e3,$66,$3c
    !byte $20,$30,$36,$7e,$ef,$c7,$66,$3c
furnace_tick:
    lda depth
    cmp #DEPTH_COUNT
    beq +
    lda ember_count
    beq flame_timer
+
    lda fire_clock
    and #7
    bne flame_timer
    lda fire_clock
    and #8
    tax
    ldy #0
-
    lda flame_art,x
    sta $4800+238*8,y
    inx
    iny
    cpy #8
    bcc -
flame_timer:
    lda fire_clock
    inc fire_clock
    ldx depth
    cpx #DEPTH_COUNT
    beq +
    jmp burn_tick
+
    cmp #16
    bcc flame_add
    sec
    sbc #HALF_SECOND*6
    cmp #16
    bcs flame_done
    tax
    jsr flame_position
flame_remove:
    ; While the knight is over this cell its ground is in one of
    ; four underlay planes. Clear that exact plane, never the knight.
    lda (srcptr),y
    cmp #FIRE_TILE
    beq flame_clear
    lda a_left
    sec
    sbc a_x
    cmp #2
    bcs flame_done
    sta g_tmp
    lda a_top
    sec
    sbc a_y
    cmp #2
    bcs flame_done
    asl
    adc g_tmp
    adc #>A_SAVED
    sta srcptr+1
    lda #0
    sta srcptr
    tay
    lda (srcptr),y
    cmp #FIRE_TILE
    bne flame_done
    lda #0
    sta (srcptr),y
    rts
flame_clear:
    lda #0
    beq flame_write
flame_add:
    tax
    bne +
    lda fire_wave
    eor #1
    sta fire_wave
+
    jsr flame_position
    lda (srcptr),y
    bne flame_done
    lda #FIRE_TILE
flame_write:
    sta (srcptr),y
    jmp ground_dirty
flame_done:
    rts
flame_position:
    lda fire_y,x
    clc
    adc fire_wave
    sta a_top
    tay
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    lda fire_x,x
    sta a_left
    tay
    rts

; Test all four cells after movement. A single fire hit uses the same
; resistance, ward, grace and priority sound path as enemy fireballs.
burn_contact:
    lda fire_delay
    beq +
    dec fire_delay
    bne burn_safe
+
    lda chill
    beq +
    rts
+
!for n,0,3 {
    lda A_SAVED+n*256
    cmp #FIRE_TILE
    beq burning
}
burn_safe:
    rts
burning:
    lda #HALF_SECOND
    sta fire_delay
    lda #FIRE
    sta incoming_type
    lda depth
    cmp #DEPTH_COUNT
    bne +
    lda #6
    jmp reduce_fire
+
    ldy harm_band
    lda fire_floor,y
    jmp reduce_fire

; The terminal panel blocks movement, travel, menus and combat. A
; fresh adventure is an explicit action, never a held fire button.
win_input:
    lda repaint
    bne victory_done
    lda action_keys
    and #2
    bne win_restart
    lda mouse_click
    beq victory_done
    jsr ui_probe
    lda ui_y
    sec
    sbc #12
    cmp #3
    bcs victory_done
    lda ui_x
    sec
    sbc #8
    cmp #16
    bcs victory_done
win_restart:
    jmp accept_reset
victory_done:
    rts
win_row:
    jsr trophy_row
    ldy win_lines,x
    bmi victory_done
    tya
    asl
    asl
    asl
    asl
    tax
    ldy #8
-
    lda win_text,x
    sta (dstptr),y
    lda #7
    sta (map_a),y
    inx
    iny
    cpy #24
    bcc -
    rts
win_lines: !byte -1,-1,-1,0,-1,1,2,-1,-1,4,5,-1,6,3,7,-1,-1,-1
win_text: !scr " *  victory!  * ","   cindermaw    ","   has fallen   "," ( new game )   "
    !scr "    level 00    "," gold           "
    !byte 75
    !fill 14,76
    !byte 77,80
    !fill 14,81
    !byte 82
win_title: !scr "you win!           return for a new game"
