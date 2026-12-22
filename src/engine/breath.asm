; Dragon cones use the three existing, wall-tested trajectories.
; Admit a single new fire per simulation tick. Circular expiry keeps
; the work constant even if several dragons breathe at once.
burn_x: !fill 128,0
burn_y: !fill 128,0
ember_count: !byte 0
breath_slot: !byte 0
chill: !byte 0
burn_tick:
    and #127
    sta breath_slot
    tax
    lda burn_x,x
    beq no_embers
    sta a_left
    lda #0
    sta burn_x,x
    dec ember_count
    lda burn_y,x
    sta a_top
    tay
    lda cache_lo,y
    sta srcptr
    lda cache_hi,y
    sta srcptr+1
    ldy a_left
    jmp flame_remove
no_embers:
    rts
; Called with (srcptr),Y on bare ground and X the missile index.
bolt_floor:
    lda shot_type,x
    cmp #8
    bne trail_done
    lda depth
    cmp #DEPTH_COUNT
    beq trail_done
    lda shot_y,x
    sta a_top
    jsr ignite_floor
    ldx bolt_index
trail_done:
    jmp bolt_show

; (srcptr),Y addresses bare ground. Both sources share the same
; expiry ring so two new fires never compete for the same slot.
ignite_floor:
    ldx breath_slot
    lda burn_x,x
    bne no_embers
    lda #FIRE_TILE
    sta (srcptr),y
    tya
    sta burn_x,x
    inc ember_count
    sta a_left
    lda a_top
    sta burn_y,x
    jmp ground_dirty

; Voice 3 is shared with impacts. Give the breath sweep the priority
; of a normal launch so the sound of taking damage always cuts in.
whoosh:
    lda fx_priority
    ora fx_pending
    bne no_embers
    lda #5
    sta fx_pending
    rts
; Secondary effects cost no extra slots. Cross guards for half a
; second and Frost slows turn scheduling for a second. Missiles
; continue moving. Never shorten an existing resurrection grace.
cast_utility:
    ldx walk_power
    cpx #3
    bne +
    lda invincible
    cmp #HALF_SECOND
    bcs no_embers
    lda #HALF_SECOND
    sta invincible
    rts
+
    cpx #4
    bne no_embers
    lda #HALF_SECOND*2
    sta chill
    rts
turn_quota:
    lda chill
    beq +
    dec chill
    lda #4
    rts
+
    lda #8
    rts
