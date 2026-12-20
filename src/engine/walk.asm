; Interactive dungeon. The player has the same 2x2 collision and underlay
; as the scripted knight. Only the input, camera triggers and powers change.
walk_move: !byte 0
walk_last: !byte 0
walk_tap: !byte 0
walk_keys: !byte 0
walk_held: !byte 0
walk_cast: !byte 0
walk_power: !byte 0
walk_life: !byte 0

; Scan CIA1 even during a pan. Keep a short tap until the next player turn
; and latch each new power press once. Port B stays input. Between scans
; drive only the two SID paddle selector lines, selecting control port 1.
walk_scan:
    lda #$ff
    sta $dc00
    sta $dc02
    ; H and J exercise both directions of the health gauge until combat.
    lda #$f7
    sta $dc00
    lda $dc01
    eor #$ff
    and #32
    sta health_keys
    lda #$ef
    sta $dc00
    lda $dc01
    eor #$ff
    and #4
    ora health_keys
    sta health_keys
    lda #$fd
    sta $dc00
    lda $dc01
    eor #$ff
    sta walk_keys                  ; 3 W A 4 ... S
    lda #$fb
    sta $dc00
    lda $dc01
    eor #$ff
    tay                            ; 5 ... D 6
    lda #$7f
    sta $dc00
    lda $dc01
    eor #$ff
    ldx #$c0
    stx $dc02
    ldx #$40
    stx $dc00
    ldx #0
    ; The right mouse button grounds PB0, shared with keys 1, 3 and 5.
    bit mouse_right
    bmi walk_no_number
    and #9                         ; 1 and 2
    bne walk_low_keys
    lda walk_keys
    and #9
    bne walk_mid_keys
    tya
    and #9
    beq walk_no_number
    ldx #4
    bne walk_number
walk_mid_keys:
    ldx #2
    bne walk_number
walk_low_keys:
    ldx #0
walk_number:
    inx
    and #1
    bne +
    inx
+
    cpx walk_held
    beq walk_no_number
    stx walk_cast
walk_no_number:
    stx walk_held
    ; Movement values 1..4 encode east, south, west, north. Zero is idle.
    ldx #1
    tya
    and #4
    bne walk_direction
    inx
    lda walk_keys
    and #32
    bne walk_direction
    inx
    lda walk_keys
    and #4
    bne walk_direction
    inx
    lda walk_keys
    and #2
    bne walk_direction
    ldx #0
    beq walk_save
walk_direction:
    cpx walk_last
    beq walk_save
    stx walk_tap
walk_save:
    stx walk_last
    stx walk_move
    rts

walk_step:
    jsr orb_step
    ; Keep the original eight-tick movement cadence and dirty-cell budget.
    lda a_tick
    and #7
    bne walk_powers
    ldx walk_tap
    bne +
    ldx walk_move
    beq walk_powers
+
    dex
    stx a_dir
    ldx #0
    stx walk_tap
    jsr a_move
    jsr minimap_step
    ; The knight's actual position determines the camera, including after
    ; a blocked step or immediate reversal in a doorway. Each move changes
    ; only one axis, so a pan always fits the existing frozen-strip kernel.
    ldx a_x
    ldy a_y
    lda walk_column,x
    clc
    adc walk_row,y
    tax
    lda walk_site,x
    cmp a_anchor
    beq walk_powers
    ldx #0
    stx walk_life
    jmp a_start_pan

walk_powers:
    ldx walk_cast
    beq walk_continue
    lda #0
    sta walk_cast
    dex
    lda mana
    sec
    sbc mana_cost,x
    bcs walk_fire
    jsr hud_empty
walk_continue:
    lda walk_life
    beq walk_dark
    dec walk_life
    beq walk_dark
    jmp walk_fly
walk_dark:
    lda #0
    sta grid_fx_enable
    rts
walk_fire:
    sta mana
    stx walk_power
    jsr skill_step
    lda walk_power
    asl
    asl
    asl
    tax
    ldy #0
-
    lda walk_names,x
    sta $441d,y
    inx
    iny
    cpy #8
    bne -
    ; Pixel centers relative to the 32x18 playfield. Convert to VIC
    ; sprite coordinates only when publishing the active slots below.
    lda a_x
    sec
    sbc coarse_x
    asl
    asl
    asl
    clc
    adc #8
    sta walk_origin_x
    lda a_y
    sec
    sbc coarse_y
    asl
    asl
    asl
    clc
    adc #8
    sta walk_origin_y
    jsr aim_vector
    ldx walk_power
    lda walk_count,x
    sta walk_slots
    ldy walk_offset,x
    ldx #0
walk_spawn:
    lda walk_angles,y
    clc
    adc walk_facing
    and #7
    sta g_fx_dir,x
    ora #64
    sta grid_fx_pointer,x
    lda walk_origin_x
    sta g_fx_x,x
    lda walk_origin_y
    sta g_fx_y,x
    inx
    iny
    cpx walk_slots
    bne walk_spawn
    lda #$ff
    sta walk_alive
    lda #90
    sta walk_life
walk_fly:
    jsr aim_advance
    lda #0
    sta grid_fx_msb
    sta grid_fx_enable
    ldx walk_slots
walk_particle:
    dex
    lda walk_alive
    and bit_masks,x
    beq walk_next
    jsr aim_step
    lda g_fx_x,x
    cmp #6
    bcc walk_clip
    cmp #250
    bcs walk_clip
    ; VIC left edge + char margin + fine scroll - sprite center.
    clc
    adc #43
    sta actor_x,x
    bcc +
    lda grid_fx_msb
    ora bit_masks,x
    sta grid_fx_msb
+
    lda g_fx_y,x
    cmp #14
    bcc walk_clip
    cmp #132
    bcs walk_clip
    clc
    adc #56
    sta actor_y,x
    lda grid_fx_enable
    ora bit_masks,x
    sta grid_fx_enable
    jmp walk_next
walk_clip:
    ; Never wrap into a different edge or draw over the fixed HUD.
    lda bit_masks,x
    eor #$ff
    and walk_alive
    sta walk_alive
walk_next:
    cpx #0
    bne walk_particle
    jmp aim_slots

; Each number fires a distinct formation. Slots are reused on the next
; cast. Hit detection and damage are still outside the walking test.
walk_count: !byte 1,2,3,4,4,8
walk_offset: !byte 0,1,3,6,10,14
walk_angles:
    !byte 0                          ; bolt
    !byte 0,4                        ; forward and backward
    !byte 7,0,1                      ; fan
    !byte 0,2,4,6                    ; cross
    !byte 1,3,5,7                    ; diagonal
    !byte 0,1,2,3,4,5,6,7            ; nova
walk_names:
    !scr "bolt    ","twin    ","fan     ","cross   ","diagonal","nova    "
walk_facing: !byte 0
walk_origin_x: !byte 0
walk_origin_y: !byte 0
walk_slots: !byte 0
walk_alive: !byte 0
