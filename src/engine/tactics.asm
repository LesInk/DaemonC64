; The active bestiary supplies one tactic per size. X stays the actor
; ID on entry to every action. Movement goes through the normal collision
; and relink routines. The phase byte is private to each monster.
choose_action:
    lda turn_trait
    cmp #ENCHANTED_ELITE
    bne +
    jmp enchanted_turn
+
    ldy a_size,x
    lda tactic-1,y
    tay
    lda actions_hi,y
    pha
    lda actions_lo,y
    pha
    rts
!macro actions .div {
    !byte ((pursue-1)/.div)&255,((skeleton-1)/.div)&255,((dragon-1)/.div)&255,((weave-1)/.div)&255
    !byte ((guard_post-1)/.div)&255,((kite-1)/.div)&255,((ambush-1)/.div)&255,((scatter-1)/.div)&255
    !byte ((lumber-1)/.div)&255,((raid-1)/.div)&255,((line_shot-1)/.div)&255,((orbit-1)/.div)&255
    !byte ((sentinel-1)/.div)&255,((breakthrough-1)/.div)&255,((harry-1)/.div)&255,((stalk-1)/.div)&255
}
actions_lo: +actions 1
actions_hi: +actions 256

; Archers fire on a fixed cadence. Skirmishers use the recovery turns
; to break contact, circle, or advance. A full missile pool retries.
guard_post:
    lda enemy_phase,x
    bne wait_turn
    lda #2
    bne launch_bolt
kite:
    lda enemy_phase,x
    beq shoot
    dec enemy_phase,x
    lda ai_range
    cmp #5
    bcc fall_back
    jmp sidestep
shoot:
    lda #3
launch_bolt:
    sta enemy_phase,x
    lda #6
    jmp enemy_fire
wait_turn:
    dec enemy_phase,x
    rts
ambush:
    lda ai_range
    cmp #7
    bcc close_in
    rts
stalk:
    lda ai_range
    cmp #4
    bcc close_in
    ; A leech tracks the player's lane before rushing in.
    lda ai_dx
    beq close_in
    lda ai_dy
    beq close_in
    jmp approach_minor
lumber:
    lda enemy_phase,x
    beq wind_up
    dec enemy_phase,x
    jmp close_in
wind_up:
    lda #3
    sta enemy_phase,x
    rts
weave:
    lda ai_range
    cmp #3
    bcc close_in
    lda enemy_phase,x
    eor #1
    sta enemy_phase,x
    bne sidestep
close_in:
    jmp pursue
fall_back:
    jsr facing
    lda ai_dir
    eor #2
    jmp ai_retry
approach_minor:
    jsr facing
    lda ai_alt
    jmp ai_retry
sidestep:
    jsr facing
    lda ai_dir
    clc
    adc #1
    and #3
    cpx #128
    bcc +
    eor #2
+
    jmp ai_retry
raid:
    lda ai_range
    cmp #6
    bcs close_in
    jmp skeleton
line_shot:
    lda enemy_phase,x
    beq +
    dec enemy_phase,x
    jmp close_in
+
    lda ai_dx
    beq line_fire
    lda ai_dy
    beq line_fire
    jmp approach_minor
line_fire:
    jmp shoot
orbit:
    lda enemy_phase,x
    beq line_fire
    dec enemy_phase,x
    jmp sidestep
harry:
    lda ai_range
    cmp #5
    bcs weave
    jmp kite

; Cone casters share the same reserve-three-slots rule as the dragon.
; A large enemy can leave melee between its two strikes (phase 128).
scatter:
    lda enemy_phase,x
    beq fire_cone
    jsr cool_cone
    jmp fall_back
sentinel:
    lda ai_range
    cmp #7
    bcs guard_fire
    lda enemy_phase,x
    beq fire_cone
    jmp cool_cone
guard_fire:
    lda enemy_phase,x
    bne cool_cone
    lda #4
    sta enemy_phase,x
    lda #7
    jmp enemy_fire
breakthrough:
    lda ai_range
    cmp #6
    bcs charge_in
    lda enemy_phase,x
    beq fire_cone
    jsr cool_cone
charge_in:
    jmp pursue
fire_cone:
    lda #4
    sta enemy_phase,x
    lda #8
    jmp enemy_fire
cool_cone:
    lda enemy_phase,x
    bpl +
    lda #4
    sta enemy_phase,x
+
    dec enemy_phase,x
    rts
