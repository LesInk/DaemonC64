; The only two giants in this room are real members of the normal
; turn and loot lists. A fallen giant releases its seal immediately.
boss_phase: !byte 1
phase_rest: !byte 0
attack_number: !byte 0
extra_rays: !byte 0
burst_angle: !byte 0
fire_delay: !byte 0
eruption: !byte 0
ember_life: !byte 0
eruption_x: !byte 0
eruption_y: !byte 0
seals:
    lda enemy_hp+49
    ora enemy_hp+153
    rts
damage_boss:
    inc hit_used
    jsr seals
    ora phase_rest
    bne boss_safe
    lda #2
    jsr request_sound
    ; Scales cut arrows to one quarter and magic to one half. Round
    ; up each step. Risking point-blank melee bypasses the scales.
    lda melee_flag
    bne +
    lda outgoing_type
    bne scaled_once
    lsr damage
    bcc scaled_once
    inc damage
scaled_once:
    lsr damage
    bcc +
    inc damage
+
    lda enemy_hp+BOSS_ID
    sec
    sbc damage
    beq break_phase
    bcc break_phase
    sta enemy_hp+BOSS_ID
boss_safe:
    rts
break_phase:
    lda boss_phase
    cmp #3
    bcc next_phase
    lda #0
    sta enemy_hp+BOSS_ID
    inc victory
    rts
next_phase:
    inc boss_phase
    lda #BOSS_HP
    sta enemy_hp+BOSS_ID
    lda #HALF_SECOND*2
    sta phase_rest
    sta blast_clock
    lda #0
    sta attack_number
    sta extra_rays
    sta eruption
    rts

boss_hint:
    jsr seals
    beq +
    lda #30
    jmp hud_compare
+
    lda boss_phase
    ora #48
    sta boss_digits+5
    lda enemy_hp+BOSS_ID
    ldx #48
    cmp #100
    bcc +
    sbc #100
    inx
+
    stx boss_digits
    jsr two_digits
    stx boss_digits+1
    sta boss_digits+2
    lda #10
    jmp hud_message

; Runs before the I/O bank switch. The arena never pans. Signal a
; charge on the four center cells, blue shields and white hot windup.
boss_cues:
    lda #14
    ldx phase_rest
    bne color_core
    lda blast_clock
    cmp #HALF_SECOND
    bcc charging
    jsr seals
    beq +
    lda #14
    bne color_core
+
    lda #2
    bne color_core
charging:
    and #4
    beq +
    lda #7
    bne color_core
+
    lda #1
color_core:
!for n,0,3 {
    sta $d800+(FIELD_ROW+BOSS_Y+1+(n>>1))*40+3+BOSS_X+1+(n&1)
}
    ; Only one targeted fire can be burning. Keep its timer separate
    ; from the sweeping rings so its expiration never erases new loot.
    lda ember_life
    beq cue_done
    dec ember_life
    bne cue_done
    jsr ember_pointer
    jmp flame_remove
cue_done:
    rts
ember_pointer:
    ldy eruption_y
    sty a_top
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    ldy eruption_x
    sty a_left
    rts

; Read the knight's position once, half a second before impact.
; A dodge leaves a temporary hazard. A direct hit checks resistance
; and consumes ward just like a fireball. Never stamp over an actor.
mark_ground:
    lda a_x
    sta eruption_x
    lda a_y
    sta eruption_y
    lda #HALF_SECOND
    sta eruption
    rts
ignite_target:
    lda chill
    bne cue_done
    jsr ember_pointer
    lda (srcptr),y
    bne check_eruption
    lda #FIRE_TILE
    sta (srcptr),y
    lda #HALF_SECOND*2
    sta ember_life
    jmp ground_dirty
check_eruption:
    lda eruption_x
    sec
    sbc a_x
    cmp #2
    bcs cue_done
    lda eruption_y
    sec
    sbc a_y
    cmp #2
    bcs cue_done
    lda #FIRE
    sta incoming_type
    lda #12
    jmp reduce_fire

; Fire one extra ray per tick. Snapshot the heading, since an
; intervening player or guard shot will overwrite the aim scratch.
burst_offsets: !byte 1,7,2,6,3,5,4
burst_step:
    dec extra_rays
    ldx extra_rays
    lda burst_offsets,x
    sta spread
    lda burst_angle
    sta aim_octant
    lda #BOSS_ID
    sta shooter
    lda #7
    sta cast_type
    jmp shot_spawn
boss_pattern:
    !byte 9,7,7,7       ; guardian
    !byte 8,7,8,7       ; cone, three-way spread
    !byte 7,8,9,7       ; faster, with a final radial burst
attack_period: !byte 0,HALF_SECOND*3,HALF_SECOND*5/2,HALF_SECOND*2

furnace_attack:
    lda depth
    cmp #DEPTH_COUNT
    bne furnace_done
    lda phase_rest
    beq +
    dec phase_rest
    rts
+
    jsr sample_budget
    cmp #30
    bcs furnace_done
    lda extra_rays
    bne burst_step
    dec blast_clock
    beq release_attack
    lda eruption
    beq +
    dec eruption
    bne furnace_done
    jmp ignite_target
+
    lda blast_clock
    cmp #HALF_SECOND+1
    bne furnace_done
    lda boss_phase
    cmp #2
    bcc furnace_done
    lda ember_life
    bne furnace_done
    jmp mark_ground
furnace_done:
    rts
release_attack:
    ; Defer with the clock at one when the projectile pool is full.
    inc blast_clock
    ldx #15
-
    lda shot_life,x
    beq +
    dex
    bpl -
    rts
+
    ldx boss_phase
    lda attack_period,x
    sta blast_clock
    lda #BOSS_X
    sec
    sbc a_x
    sta ai_x
    lda #BOSS_Y
    sec
    sbc a_y
    sta ai_y
    ; Use the same rectangle test as melee monsters.
    ldx #BOSS_ID
    lda ai_x
    jsr ai_gap
    cmp #2
    bcs fire_pattern
    lda ai_y
    jsr ai_gap
    cmp #2
    bcs fire_pattern
    lda #PHYSICAL
    sta incoming_type
    lda #16
    jmp reduce_physical
fire_pattern:
    lda boss_phase
    asl
    asl
    ora attack_number
    tay
    inc attack_number
    lda attack_number
    and #3
    sta attack_number
    lda boss_pattern-4,y
    cmp #7
    bne boss_launch
    cpy #8
    bcc boss_launch
    lda #2
    cpy #15
    bne +
    ; A radial burst is followed by a longer recovery window.
    lda #HALF_SECOND*4
    sta blast_clock
    lda #7
+
    sta extra_rays
    lda #7
boss_launch:
    jsr enemy_fire
    lda aim_octant
    sta burst_angle
    rts
