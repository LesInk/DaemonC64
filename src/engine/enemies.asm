; AI runs on scheduled turns. Use rectangle separation for melee so all
; eight cells around a corner count and large monsters reach with any edge.
ai_x: !byte 0
ai_y: !byte 0
ai_dx: !byte 0
ai_dy: !byte 0
ai_range: !byte 0
ai_dir: !byte 0
ai_alt: !byte 0
ai_actor: !byte 0

enemy_turn:
    stx ai_actor
    lda a_x,x
    sec
    sbc a_x
    sta ai_x
    jsr ai_gap
    sta ai_dx
    cmp #15
    bcs wander
    lda a_y,x
    sec
    sbc a_y
    sta ai_y
    jsr ai_gap
    sta ai_dy
    cmp #10
    bcs wander
    cmp ai_dx
    bcs +
    lda ai_dx
+
    sta ai_range
    cmp #2
    bcc enemy_melee
    ; A target can leave reach before the second melee strike.
    lda enemy_phase,x
    bpl +
    lda #4
    sta enemy_phase,x
+
    jmp choose_action
wander:
    ; Off-screen actors still move. Stagger distant turns, leaving
    ; the front of the frame budget for active combat and projectiles.
    txa
    eor rounds
    and #1
    bne ai_done
    jmp a_move
ai_gap:
    bmi ai_negative
    beq ai_done
    sec
    sbc #1
    rts
ai_negative:
    eor #255
    clc
    adc #2
    sec
    sbc a_size,x
    bcs ai_done
    lda #0
ai_done:
    rts
enemy_melee:
    lda enemy_phase,x
    beq melee_hit
    cmp #128
    beq melee_second
    dec enemy_phase,x
    rts
melee_hit:
    ldy a_size,x
    lda melee_wait-1,y
    sta enemy_phase,x
    lda melee_harm-1,y
    jsr hurt_player
    lda #96
    jmp show_attack
melee_second:
    lda #4
    sta enemy_phase,x
    lda #5
    jsr hurt_player
    lda #96
    jmp show_attack
melee_wait: !byte 1,3,128
melee_harm: !byte 1,2,5

; A skeleton shoots, holds still, then closes two steps before shooting
; again. A full missile pool defers the shot to its next turn.
skeleton:
    lda enemy_phase,x
    beq skeleton_fire
    dec enemy_phase,x
    cmp #3
    bcs ai_done
    bcc pursue
skeleton_fire:
    lda #3
    sta enemy_phase,x
    lda #6
    jmp enemy_fire

; Move along the larger gap. A blocked step tries the perpendicular axis,
; including a side step around a goblin already engaged in melee.
pursue:
    jsr facing
    lda ai_dir
    sta a_dir,x
    jsr a_move
    jmp check_step
facing:
    lda #2
    bit ai_x
    bpl +
    lda #0
+
    sta ai_dir
    lda #3
    bit ai_y
    bpl +
    lda #1
+
    sta ai_alt
    lda ai_dx
    cmp ai_dy
    bcs +
    lda ai_dir
    ldy ai_alt
    sty ai_dir
    sta ai_alt
+
    rts
check_step:
    ldx ai_actor
    lda a_x,x
    cmp a_oldx
    bne ai_return
    lda a_y,x
    cmp a_oldy
    bne ai_return
    lda ai_alt
    ldy ai_dx
    beq ai_flank
    ldy ai_dy
    bne ai_retry
ai_flank:
    ldy rounds
    tya
    eor ai_actor
    and #1
    beq +
    lda ai_alt
    eor #2
    jmp ai_retry
+
    lda ai_alt
ai_retry:
    sta a_dir,x
    jmp a_move
ai_return:
    rts

dragon:
    lda enemy_phase,x
    beq breathe
    cmp #128
    bne +
    lda #4
    sta enemy_phase,x
+
    dec enemy_phase,x
    jmp pursue
breathe:
    lda #5
    sta enemy_phase,x
    lda ai_range
    cmp #6
    lda #7
    bcs enemy_fire
    lda #8
enemy_fire:
    sta cast_type
    ; Reserve the complete cone or defer this attack to the next turn.
    ; Never evict an existing player or monster shot.
    ldy #1
    cmp #8
    bne +
    ldy #3
+
    sty ai_slots
    ldy #15
-
    lda shot_life,y
    bne +
    dec ai_slots
    beq ai_ready
+
    dey
    bpl -
    lda #0
    sta enemy_phase,x
    rts
ai_slots: !byte 0
ai_ready:
    stx shooter
    ; Both centers in half-cell units. Calculate once at release. The
    ; projectile never steers after launch, so the player can dodge.
    lda ai_x
    asl
    clc
    adc a_size,x
    sta g_tmp
    lda #2
    sec
    sbc g_tmp
    sta aim_dx
    asl
    lda #0
    sbc #0
    eor #255
    sta aim_sign_x
    lda ai_y
    asl
    clc
    adc a_size,x
    sta g_tmp
    lda #2
    sec
    sbc g_tmp
    sta aim_dy
    asl
    lda #0
    sbc #0
    eor #255
    sta aim_sign_y
    lda #64
    ldy cast_type
    cpy #7
    bne +
    lda #48
+
    sta aim_speed
    jsr aim_vector
    lda #0
    sta spread
    jsr shot_spawn
    lda cast_type
    cmp #9
    bne +
    rts
+
    cmp #8
    bne show_shot
    jsr whoosh
    lda #7
    sta spread
    jsr shot_spawn
    lda #1
    sta spread
    jsr shot_spawn
show_shot:
    lda #64

; Only queued screen cells carry pose bits. Keep ground, actor ownership,
; projectile hits and the camera strip in their normal tile IDs.
; Finish this frame's turn batch here so at most one pose expires per tick.
show_attack:
    sta red_bit
    lda #1
    sta turns_left
    ldx ai_actor
    lda a_play
    and #15
    tay
    txa
    sta pose_ring,y
    jsr actor_rect
    jmp a_dirty_rect

expire_pose:
    lda a_play
    and #15
    tay
    lda pose_ring,y
    beq pose_done
    tax
    lda #0
    sta pose_ring,y
    lda enemy_hp,x
    beq pose_done
    lda enemy_flash,x
    bne pose_done
    jmp repaint_actor
pose_done:
    rts

; A short grace interval prevents overlapping hits in a single frame.
; Priority 3 preempts shooting or monster-hit sounds on the next SID tick.
hurt_fire:
    ; Normal fire protection leaves at least one point. Frost can
    ; absorb the remainder. Physical armor only applies to weapons.
    sec
    sbc fire_res
    beq +
    bcs ++
+
    lda #1
++
    ldy power+6
    beq protect
    sec
    sbc power+6
    beq no_harm
    bcs protect
no_harm:
    rts
hurt_player:
    ldy #PHYSICAL
    sty incoming_type
    ldy power+5
    beq +
    sec
    sbc power+5
    bcc no_harm
    beq no_harm
+
    sec
    sbc armor_rating
    beq +
    bcs protect
+
    lda #1
protect:
    ldy invincible
    bne no_harm
    sta g_tmp
    lda ward
    beq unprotected
    sec
    sbc g_tmp
    bcc shatter
    beq shatter
    sta ward
    rts
shatter:
    lda g_tmp
    sec
    sbc ward
    sta g_tmp
    lda #0
    sta ward
    tax
    jsr paint_power
    lda g_tmp
    beq no_harm
unprotected:
    lda health
    sec
    sbc g_tmp
    bcs +
    lda #0
+
    sta health
    lda #12
    sta player_flash
    clc
    adc power+8
    sta invincible
    lda #3
    jmp request_sound
