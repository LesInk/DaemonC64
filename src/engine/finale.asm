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
    lda #0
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
!for cell,0,15 {
    lda #44+cell
    sta $8000+(BOSS_Y+(cell >> 2))*128+BOSS_X+(cell & 3)
}
    lda #28
    sta $8183
    lda #22
    sta $8605
    lda #27
    sta $8389
    jmp mark_stairs

; Y retains the angle for spread velocity. The renderer ORs bit 6
; into the sprite pointer, already set on the three enemy sprites.
missile_sprite:
    lda cast_type
    cmp #6
    bcs +
    tya
    jmp store_missile
+
    sty g_tmp
    tay
    lda hostile_art-6,y
    ldy g_tmp
store_missile:
    sta shot_art,x
    rts
hostile_art: !byte $cd,$ce,$ce,$cf

damage_boss:
    inc hit_used
    lda #2
    jsr request_sound
    lda enemy_hp+BOSS_ID
    sec
    sbc damage
    beq boss_dead
    bcc boss_dead
    sta enemy_hp+BOSS_ID
    rts
boss_dead:
    lda #0
    sta enemy_hp+BOSS_ID
    inc victory
    rts
boss_hint:
    lda enemy_hp+BOSS_ID
    ldx #48
    cmp #100
    bcc +
    sbc #100
    inx
+
    stx hud_messages+213
    jsr two_digits
    stx hud_messages+214
    sta hud_messages+215
    lda #10
    jmp hud_message

; Schedule the heavy shot after player impacts. On a busy tick defer
; the attack instead of evicting any of the 16 in-flight projectiles.
furnace_attack:
    lda depth
    cmp #DEPTH_COUNT
    bne furnace_done
    dec blast_clock
    bne furnace_done
    inc blast_clock
    jsr sample_budget
    cmp #30
    bcs furnace_done
    ldx #15
-
    lda shot_life,x
    beq +
    dex
    bpl -
    rts
+
    lda #HALF_SECOND*3
    sta blast_clock
    lda #BOSS_X
    sec
    sbc a_x
    sta ai_x
    lda #BOSS_Y
    sec
    sbc a_y
    sta ai_y
    ldx #BOSS_ID
    lda #9
    jmp enemy_fire
furnace_done:
    rts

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
!for n,0,3 {
    lda A_SAVED+n*256
    cmp #FIRE_TILE
    beq burning
}
    rts
burning:
    lda #FIRE
    sta incoming_type
    lda #4
    jmp hurt_fire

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
win_lines: !byte -1,-1,-1,-1,0,-1,-1,1,2,-1,-1,-1,-1,3,-1,-1,-1,-1
win_text: !scr " *  victory!  * ","   cindermaw    ","   has fallen   "," ( new game )   "
win_title: !scr "you win!           return for a new game"
