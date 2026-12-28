; This segment lives under the I/O page. Call only with $01=$34. IRQs
; temporarily restore I/O. Simulation never writes VIC, SID or CIA here.
combat_step:
    lda #0
    sta hit_used
    sta grid_fx_enable
    sta grid_fx_msb
    jsr cast_support
    jsr burn_contact
    jsr expire_pose
    jsr expire_flash
    ; A step over loot can coincide with an XP payout, item inspection
    ; and a fresh volley. Keep the queued cast for the next frame if
    ; we have spent 28 timer pages already. Never skip the expiry rings.
    jsr sample_budget
    cmp #28
    bcs turns_done
    jsr try_cast
    lda victory
    bne turns_done
    jsr missiles
    lda victory
    bne turns_done
    jsr furnace_attack
    ; Bounded round robin. Yield before an expensive actor if the CIA
    ; timer shows insufficient time for that turn and the dirty-cell flush.
    jsr turn_quota
    sta turns_left
next_turn:
    lda a_queue
    cmp #22
    bcs turns_done
    lsr
    lsr
    sta g_tmp
    jsr sample_budget
    clc
    adc g_tmp
    cmp #30
    bcs turns_done
    ldx a_cursor
    lda enemy_hp,x
    beq skip_turn
    lda enemy_flash,x
    bne skip_turn
    lda a_size,x
    cmp #4
    beq skip_turn
    jsr monster_action
skip_turn:
    inc a_cursor
    bne +
    inc a_cursor
    inc rounds
+
    dec turns_left
    bne next_turn
turns_done:
    rts

try_cast:
    ldx walk_cast
    beq cast_done
    lda #0
    sta walk_cast
    cpx #7
    bne +
    jmp try_melee
+
    dex
    lda mana
    sec
    sbc mana_cost,x
    bcs cast_space
    jmp try_melee
cast_space:
    ldy skill_delay,x
    bne cast_done
    ; Don't replace existing missiles, including those from enemies.
    ; Wait for enough slots to emit the complete chosen formation.
    sta mana_after
    ; Count down the free slots needed without pushing the accumulator
    ; for every occupied slot. A partial formation still costs no mana.
    lda walk_count,x
    sta g_tmp
    ldy #15
-
    lda shot_life,y
    bne +
    dec g_tmp
    beq cast_ready
+
    dey
    bpl -
cast_done:
    rts
cast_ready:
    lda mana_after
    sta mana
    lda skill_max,x
    sta skill_delay,x
    stx walk_power
    stx cast_type
    jsr game_select
    jsr cast_utility
    lda #0
    sta shooter
    sta aim_octant
    ldx walk_power
    cpx #3
    bcs +
    jsr player_aim
+
    ldx walk_power
    lda walk_count,x
    sta rays_left
    lda walk_offset,x
    sta ray_index
-
    ldy ray_index
    lda walk_angles,y
    sta spread
    jsr shot_spawn
    inc ray_index
    dec rays_left
    bne -
    lda #1
    jmp request_sound
mana_after: !byte 0
rays_left: !byte 0
ray_index: !byte 0
request_sound:
    cmp fx_pending
    bcc +
    sta fx_pending
+
    rts

; Alternate the even and odd sets of eight missiles. Rotate the first
; logical slot so that an eighth visible missile is never starved by the
; seven hardware sprites available behind the crosshair.
missiles:
    lda #0
    sta shown
    lda a_play
    and #15
    sta first_bolt
    tax
bolt_loop:
    lda shot_life,x
    beq bolt_skip
    stx bolt_index
    ; Leave time for a collision, its dirty cells and the lower border.
    ; The starting slot rotates, so deferred missiles get another turn.
    jsr sample_budget
    cmp #36
    bcc +
    rts
+
    jsr advance_bolt
    lda victory
    bne bolts_done
    ldx bolt_index
bolt_skip:
    ; Eight advances by two return to the first slot, including wrap.
    ; Empty slots never spill X to RAM or touch the stack.
    inx
    inx
    txa
    and #15
    tax
    cpx first_bolt
    bne bolt_loop
bolts_done:
    rts

!macro integrate .frac,.whole,.velocity {
    lda .velocity,x
    bpl .positive
    clc
    adc .frac,x
    sta .frac,x
    bcs .done
    dec .whole,x
    jmp .done
.positive:
    clc
    adc .frac,x
    sta .frac,x
    bcc .done
    inc .whole,x
.done:
}
advance_bolt:
    lda shot_life,x
    bpl +
    jmp delay_twin
+
    +integrate shot_fx,shot_x,shot_vx
    +integrate shot_fy,shot_y,shot_vy
    ldy shot_y,x
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    ldy shot_x,x
    lda (srcptr),y
    bne +
    jmp bolt_floor
+
    ; Negative entries block the bolt. All except rock ($80) and
    ; the shared knight/skeleton footprint resolve without a box test.
    cmp #65
    bcs bolt_clear
    tay
    lda terrain_class,y
    bpl bolt_clear
    cmp #$a0
    bcs bolt_monster
    cmp #$80
    bne bolt_actor
    jmp bolt_stop
bolt_clear:
    jmp bolt_show
bolt_actor:
    ; Knight and skeleton share two glyphs. Test coordinates to determine
    ; which side owns a cell. Friendly projectiles pass through allies.
    lda shot_x,x
    sec
    sbc a_x
    cmp #2
    bcs bolt_monster
    lda shot_y,x
    sec
    sbc a_y
    cmp #2
    bcs bolt_monster
    ldy shot_type,x
    cpy #6
    bcc bolt_show
    lda damage_school,y
    sta incoming_type
    beq physical_bolt
    lda spell_harm-6,y
    jsr hurt_fire
    jmp bolt_stop
physical_bolt:
    lda spell_harm-6,y
    jsr hurt_player
    jmp bolt_stop
bolt_monster:
    lda shot_type,x
    cmp #6
    bcs bolt_show
    lda hit_used
    bne bolt_wait
    jsr hurt_enemy
    jmp bolt_stop
bolt_wait:
    ; Multiple rays can contact different actors simultaneously. Roll
    ; back this substep and service the next contact on its next turn.
    lda shot_fx,x
    sec
    sbc shot_vx,x
    sta shot_fx,x
    lda shot_vx,x
    bmi +
    bcs bolt_back_y
    dec shot_x,x
    jmp bolt_back_y
+
    bcc bolt_back_y
    inc shot_x,x
bolt_back_y:
    lda shot_fy,x
    sec
    sbc shot_vy,x
    sta shot_fy,x
    lda shot_vy,x
    bmi +
    bcs bolt_end
    dec shot_y,x
    rts
+
    bcc bolt_end
    inc shot_y,x
    rts
bolt_stop:
    ldx bolt_index
    lda #0
    sta shot_life,x
bolt_end:
    rts
bolt_show:
    dec shot_life,x
    beq bolt_end
    ldy shown
    cpy #7
    bcs bolt_end
    lda shot_y,x
    sec
    sbc coarse_y
    cmp #18
    bcs bolt_end
    asl
    asl
    asl
    sta g_tmp
    lda shot_fy,x
    lsr
    lsr
    lsr
    lsr
    lsr
    ora g_tmp                ; top three fractional bits fill the low three zeros
    cmp #14
    bcc bolt_end
    cmp #132
    bcs bolt_end
    adc #56
    iny
    sta actor_y,y
    lda shot_x,x
    sec
    sbc coarse_x
    cmp #32
    bcs bolt_end
    asl
    asl
    asl
    sta g_tmp
    lda shot_fx,x
    lsr
    lsr
    lsr
    lsr
    lsr
    ora g_tmp                ; top three fractional bits fill the low three zeros
    cmp #6
    bcc bolt_end
    cmp #250
    bcs bolt_end
    adc #43
    sta actor_x,y
    bcc +
    lda grid_fx_msb
    ora bit_masks,y
    sta grid_fx_msb
+
    sty shown
    lda shot_art,x
    sta grid_fx_pointer,y
    lda grid_fx_enable
    ora bit_masks,y
    sta grid_fx_enable
    lda shot_type,x
    tax
    lda bolt_colors,x
    sta shot_color,y
    rts
bolt_colors: !byte 3,14,8,7,14,1,15,7,8,10
spell_harm: !byte 2,4,3,20
; Physical weapons, fire magic and arcane magic. Classify each
; projectile at impact so arrows still use DEX after a skill switch.
PHYSICAL = 0
FIRE = 1
ARCANE = 2
damage_school: !byte PHYSICAL,PHYSICAL,FIRE,ARCANE,ARCANE,ARCANE,PHYSICAL,FIRE,FIRE,FIRE
shown: !byte 0
first_bolt: !byte 0

; The list indexed by top row turns an impact into a stable monster ID.
; Every enemy tile, even the transparent tile between a dragon's legs,
; has a known vertical offset within its parent shape.
actor_relink:
    lda a_oldy
    cmp a_newy
    beq linked
    jsr unlink
    ldy a_newy
    lda row_heads,y
    sta actor_next,x
    txa
    sta row_heads,y
linked:
    rts
unlink:
    ldx a_actor
    ldy a_y,x
    txa
    cmp row_heads,y
    bne unlink_middle
    lda actor_next,x
    sta row_heads,y
    rts
unlink_middle:
    lda row_heads,y
    tay
-
    lda actor_next,y
    cmp a_actor
    beq +
    tay
    bne -
    inc a_fault
    rts
+
    lda actor_next,x
    sta actor_next,y
    rts

hurt_enemy:
    ldy shot_x,x
    sty impact_x
    lda shot_y,x
    sta impact_y
find_impact:
    lda (srcptr),y
    cmp #44
    bcc +
    ldx #255
    bne impact
+
    tay
    lda impact_y
    sec
    sbc tile_offset,y
    tay
    lda row_heads,y
    tax
-
    beq bad_impact
    lda impact_x
    sec
    sbc a_x,x
    cmp a_size,x
    bcc impact
    lda actor_next,x
    tax
    jmp -
bad_impact:
    inc a_fault
    rts
impact:
    lda melee_flag
    beq +
    jmp melee_hit_target
+
    ldy bolt_index
    lda shot_type,y
    tay
    lda damage_school,y
    sta outgoing_type
    bne spell_attack
    lda skill_damage,y
    clc
    adc shot_bonus
    jmp hit_value
spell_attack:
    lda skill_damage,y
    clc
    adc spell_bonus
hit_value:
    sta damage
    jsr apply_control
    lda power+3
    beq take_hit
    ldy #1
    jsr restore_stat
take_hit:
    jsr elite_armor
    lda a_size,x
    cmp #4
    bne +
    jmp damage_boss
+
    lda enemy_hp,x
    beq impact_done
    sec
    sbc damage
    bcs +
    lda #0
+
    sta enemy_hp,x
    inc hit_used
    lda #2
    jsr request_sound
    lda enemy_flash,x
    bne impact_done
    lda a_play
    and #7
    tay
    txa
    sta flash_ring,y
    lda #1
    sta enemy_flash,x
    jmp repaint_actor
impact_done:
    rts
impact_x: !byte 0

; A lethal hit still gets eight visible ticks of red. Hold that monster
; still until the flash ends, then restore the ground and roll for loot.
expire_flash:
    lda a_play
    and #7
    tay
    lda flash_ring,y
    beq impact_done
    tax
    lda #0
    sta flash_ring,y
    sta enemy_flash,x
    lda enemy_hp,x
    bne repaint_actor
    stx a_actor
    jsr remember_death
    ldx a_actor
    jsr arm_explosion
    jsr unlink
    jsr gain_xp
    jsr drop_coin
    jsr remove_body
    jmp settle_gear
remove_body:
    ldx a_actor
    jsr actor_rect
    lda a_left
    sta a_oldx
    lda a_top
    sta a_oldy
    lda a_width
    cmp #2
    beq kill_two
    bcc kill_one
    jmp a_three
kill_two:
    jmp a_two
kill_one:
    jmp a_one
repaint_actor:
    jsr actor_rect
    jmp a_dirty
actor_rect:
    stx a_actor
    lda a_x,x
    sta a_left
    lda a_y,x
    sta a_top
    lda a_size,x
    sta a_width
    sta a_height
    rts

; Prefer a free cell in the dead monster's underlay. If the footprint
; is completely covered by treasure or stairs, use a nearby bare cell.
drop_coin:
    lda #0
    sta dropped_gear
    jsr roll_loot
    beq coin_none
    bpl +
    sta dropped_gear
    rts
+
    sta drop_tile
    ldy a_actor
    lda A_SAVED,y
    beq coin_here
    ldx #7
-
    ldy a_actor
    lda a_y,y
    clc
    adc around_y,x
    sta a_top
    tay
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    ldy a_actor
    lda a_x,y
    clc
    adc around_x,x
    tay
    lda (srcptr),y
    beq nearby_coin
    dex
    bpl -
    ; No space. Never overwrite stairs, trim or another item.
coin_none:
    rts
nearby_coin:
    sty a_left
    lda drop_tile
    sta (srcptr),y
    lda #1
    sta a_width
    sta a_height
    jmp a_dirty
coin_here:
    lda drop_tile
    sta A_SAVED,y
    rts
drop_tile: !byte 0
around_x: !byte -1,0,1,-1,1,-1,0,1
around_y: !byte -1,-1,-1,0,0,1,1,1
!source "src/engine/enemies.asm"
