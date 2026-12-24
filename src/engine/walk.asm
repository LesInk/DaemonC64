; Interactive dungeon. The player has the same 2x2 collision and underlay
; as the scripted knight. Only the input, camera triggers and powers change.
walk_move: !byte 0
walk_last: !byte 0
walk_tap: !byte 0
walk_keys: !byte 0
walk_held: !byte 0
walk_pick: !byte 0
walk_cast: !byte 0
walk_power: !byte 0
map_sample: !byte 0

; Scan CIA1 outside the tight camera copy loop. Keep a tap until the
; next player turn. Power keys only select. Port B stays input. Between scans
; drive only the two SID paddle selector lines, selecting control port 1.
queued_drinks: !byte 0
pan_drink:
    lda #$ff
    sta $dc02
    lda #$7f
    sta $dc00
    lda $dc01
    eor #255
    and #64
    lsr
    tax
    lda #$fd
    sta $dc00
    lda $dc01
    eor #255
    and #64
    sta action_keys
    txa
    ora action_keys
    tax
    eor held_keys
    stx held_keys
    and held_keys
    ora queued_drinks
    sta queued_drinks
    lda #$c0
    sta $dc02
    lda #$40
    sta $dc00
    rts
walk_scan:
    lda #$ff
    sta $dc00
    sta $dc02
    jsr scan_depth
    ; RETURN resumes after defeat. M and the left button both pull
    ; PB4 low. Require M on consecutive scans bracketed by released
    ; button samples. A click can change level mid-scan on a real CIA.
    lda #$fe
    sta $dc00
    lda $dc01
    eor #255
    and #2
    sta action_keys
    lda #$ef
    sta $dc00
    lda $dc01
    ora mouse_down
    eor #255
    and #16
    ldx #$ff
    stx $dc00
    and $dc01
    tax
    and map_sample
    stx map_sample
    ora action_keys
    sta action_keys
    jsr scan_panels
    lda #$fd
    sta $dc00
left_shift_sample:
    lda $dc01
left_shift_release:
    eor #$ff
    sta walk_keys                  ; 3 W A 4 ... S
    lda #$fb
    sta $dc00
scroll_sample:
    lda $dc01
scroll_release:
    eor #$ff
    tay                            ; 5 ... D 6, T on bit 6
    and #34
    tax
    eor utility_last
    stx utility_last
    and utility_last
    sta utility_edge
    tya
    and #64
    tax
    eor scroll_held
    stx scroll_held
    and scroll_held
    sta scroll_edge
    lda walk_keys
    and #64
    ora action_keys
    sta action_keys
    lda #$7f
    sta $dc00
    lda $dc01
    eor #$ff
    pha
    and #64
    lsr
    ora action_keys
    tax
    eor held_keys
    stx held_keys
    and held_keys
    sta action_keys
    pla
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
walk_no_number:
    cpx walk_held
    beq +
    stx walk_pick
    stx walk_held
+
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

action_keys: !byte 0
held_keys: !byte 0
walk_auto: !byte 0
dest_x: !byte 0
dest_y: !byte 0
walk_retry: !byte 0

walk_step:
    ; The wake step has already moved the knight. On the following
    ; tick service combat without taking a second step on a held key.
    lda skip_step
    beq +
    dec skip_step
    rts
+
    lda a_tick
    ldx power+10
    beq +
    and #3
+
    and #7
    bne walk_done
    ldx walk_tap
    bne walk_manual
    ldx walk_move
    bne walk_manual
    lda walk_auto
    beq walk_done
    ; Follow the largest remaining component. If a wall blocks it, try
    ; the other axis on the next step. WASD always cancels the target.
    lda dest_x
    sec
    sbc a_x
    jsr magnitude
    sta g_tmp
    lda dest_y
    sec
    sbc a_y
    jsr magnitude
    cmp g_tmp
    bcc walk_horizontal
    cmp #0
    beq walk_cancel
    ldy walk_retry
    beq walk_vertical
    lda g_tmp
    beq walk_cancel
    bne walk_eastwest
walk_horizontal:
    ldy walk_retry
    beq walk_eastwest
    cmp #0
    beq walk_cancel
walk_vertical:
    ldx #2
    lda dest_y
    cmp a_y
    bcs walk_try
    ldx #4
    bne walk_try
walk_eastwest:
    ldx #1
    lda dest_x
    cmp a_x
    bcs walk_try
    ldx #3
    bne walk_try
walk_cancel:
    lda #0
    sta walk_auto
walk_done:
    rts
walk_manual:
    lda #0
    sta walk_auto
walk_try:
    dex
    stx a_dir
    ldx #0
    stx walk_tap
    jsr a_move
    lda a_x
    cmp a_oldx
    bne walk_moved
    lda a_y
    cmp a_oldy
    bne walk_moved
    inc walk_retry
    lda walk_retry
    cmp #2
    bcs walk_cancel
    rts
walk_moved:
    lda #1
    sta game_started
    lda #0
    sta walk_retry
    jsr collect_items
    lda stair_cmd
    ora panel
    bne walk_done
    lda depth
    cmp #DEPTH_COUNT
    beq walk_done
    lda a_x
    jsr view_axis
    stx g_tmp
    lda a_y
    jsr view_axis
    lda view_row,x
    clc
    adc g_tmp
    cmp a_anchor
    beq walk_done
    jmp a_start_pan

walk_count: !byte 1,2,3,4,4,8
walk_offset: !byte 0,1,3,6,10,14
walk_angles:
    !byte 0                          ; bolt
    !byte 0,0                        ; aimed pair, delayed second bolt
    !byte 7,0,1                      ; fan
    !byte 0,2,4,6                    ; cross
    !byte 1,3,5,7                    ; diagonal
    !byte 0,1,2,3,4,5,6,7            ; nova
