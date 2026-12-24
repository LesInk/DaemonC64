; Ordinary defeat keeps the actual dungeon. The player pays once when
; accepting defeat, then shops before the heal pass runs on descent.
fallen: !byte 0
heal_id: !byte 0
defeat:
    jsr clear_harm
    lda difficulty
    beq no_tax
    ; Long division in scratch RAM. Subtract floor(wallet/divisor) from
    ; the original unsigned 24-bit balance, including high-byte borrows.
    ldx #2
-
    lda gold,x
    sta $56,x
    dex
    bpl -
    lda #0
    ldx #24
-
    asl $56
    rol $57
    rol $58
    rol
    cmp death_divisor
    bcc +
    sbc death_divisor
    inc $56
+
    dex
    bne -
    sec
!for i,0,2 {
    lda gold+i
    sbc $56+i
    sta gold+i
}
no_tax:
    lda max_hp
    sta health
    lda max_mp
    sta mana
    lda portal_live
    sta portal_trip
    jsr town_return
    lda #0
    jsr clear_blasts
    sta return_glow
    sta stair_cmd
    sta invincible
    sta player_flash
    sta swing_delay
    sta chill
    sta ward
    sta ward_phase
    sta shield_clock
    sta pulse
    sta recovery_phase
    ldx #15
-
    sta shot_life,x
    dex
    bpl -
    ldx #5
-
    sta skill_delay,x
    dex
    bpl -
    ldx #11
    jsr paint_power
    ldx #0
    jsr paint_power
    lda #1
    sta fallen
    jmp visit_town

return_from_death:
    lda #0
    sta fallen
    sta ascending
    sta panel
    sta coarse_x
    sta coarse_y
    sta a_target
    sta a_anchor
    sta a_queue
    sta a_actor
    sta a_art_index
    sta heal_id
    lda depth
    cmp #DEPTH_COUNT
    bne +
    ; A fresh arena restores every guard and all three boss phases.
    ; Use the stair handoff so clearing the first map chunk runs on
    ; the following tick, separate from closing the counter.
    lda #1
    sta must_generate
    lda #19
    sta repaint
    rts
+
    ; The light stair stays clear of monsters. Restore the exact old
    ; underlay, including loot hidden under the knight at the fatal hit.
    lda a_x
    sta a_oldx
    lda a_y
    sta a_oldy
    lda #2
    sta a_newx
    sta a_newy
    sta a_x
    sta a_y
    sta a_width
    sta a_height
    sta a_left
    sta a_top
    ldx #0
    jsr a_two
    lda #1
    sta stair_lock
    lda #90
    sta invincible
    lda #6
    sta generating
    rts

; Sixteen IDs per frame keeps the heal pass away from the raster
; deadline. Never reinsert a slain actor into the spatial lists.
heal_slice:
    ldx heal_id
-
    inx
    beq heal_done
    lda enemy_hp,x
    beq +
    ldy a_size,x
    jsr spawn_health
    sta enemy_hp,x
    lda #0
    sta enemy_phase,x
+
    txa
    and #15
    bne -
    stx heal_id
    rts
heal_done:
    stx generating
    jsr map_init
    lda #0
    jmp panel_open
