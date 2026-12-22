; Select the trait before dispatch. Only Burning needs a snapshot
; of its position. Keep this off the movement path for ordinary actors.
turn_trait: !byte 255
volley_size: !byte 0
trail_x: !byte 0
trail_y: !byte 0
monster_action:
    jsr elite_trait
    sta turn_trait
    beq burning_turn
    jmp enemy_turn
burning_turn:
    stx ai_actor
    lda a_x,x
    sta trail_x
    lda a_y,x
    sta trail_y
    jsr enemy_turn
    ; At most one new ember per frame, shared with dragon breath.
    ; Pick a cell on the trailing edge, including for 2x2 and 3x3.
    ldx ai_actor
    lda a_x,x
    cmp trail_x
    beq vertical_trail
    bcs leave_trail
    lda a_size,x
    clc
    adc a_x,x
    sta trail_x
    bne leave_trail
vertical_trail:
    lda a_y,x
    cmp trail_y
    beq trait_done
    bcs leave_trail
    lda a_size,x
    clc
    adc a_y,x
    sta trail_y
leave_trail:
    ldy trail_y
    sty a_top
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    ldy trail_x
    lda (srcptr),y
    bne trait_done
    jmp ignite_floor
trait_done:
    rts

; All melee damage still passes through armor, wards and grace.
; A vampire recovers only HP actually lost, capped at its spawn HP.
elite_claw:
    ldy health
    sty before_claw
    jsr hurt_player
    lda turn_trait
    cmp #VAMPIRIC_ELITE
    bne claw_pose
    lda before_claw
    sec
    sbc health
    beq claw_pose
    ldx ai_actor
    clc
    adc enemy_hp,x
    sta before_claw
    ldy a_size,x
    jsr spawn_health
    cmp before_claw
    bcc +
    lda before_claw
+
    sta enemy_hp,x
claw_pose:
    lda #96
    jmp show_attack
before_claw: !byte 0

; Use the cone's three-slot reservation and attack pose, with the
; regular fireball sprite. Keep closing between volleys. Frost and
; Nova still suspend these turns and a full pool defers the shot.
enchanted_turn:
    lda enemy_phase,x
    beq +
    dec enemy_phase,x
    jmp pursue
+
    lda #4
    sta enemy_phase,x
    lda #7
    sta cast_type
    ldy #3
    jmp enemy_reserve
