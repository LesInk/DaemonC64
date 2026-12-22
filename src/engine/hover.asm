; mouse_identify leaves the actual tile in ground_hover. A near miss
; can inspect neighbours for aim assist, so gate on the final target.
ground_hover = $06cb
floor_hint:
    lda mouse_target
    cmp #15
    beq coin_hint
    cmp #17
    beq hp_hint
    cmp #20
    beq mp_hint
    cmp #26
    beq read_ground
badge_hint:
    lda mouse_x+1
    bne no_hint
    lda mouse_y
    sec
    sbc #160
    cmp #6
    bcs no_hint
    lda mouse_x
    sec
    sbc #56
    cmp #96
    bcs no_hint
    lsr
    lsr
    lsr
    tax
    jsr badge_value
    beq no_hint
icon_hint:
    txa
    ora #144
    rts
no_hint:
    lda #0
    rts
coin_hint:
    lda ground_hover
    cmp #17
    beq +
    clc
    adc #120
    rts
+
    lda #160
    rts
hp_hint:
    lda #164
    rts
mp_hint:
    lda #165
    rts
read_ground:
    lda mouse_cell_x
    sta gx
    lda mouse_cell_y
    sta gy
    lda ground_hover
    jmp read_box

; Supplies use the same two-line hover path as equipment. The amount
; shown for a bottle follows the current cap and equipped belt.
supply_tip:
    lda tip_rows
    cmp #2
    bne +
    ldx #1
    jsr paint_row
+
    lda #1
    sta tip_rows
    lda tip_new
    sta tip
    and #15
    tax
    lda supply_index,x
    tax
    ldy #39
    lda #32
-
    sta tip_name,y
    dey
    bpl -
    ldy #0
-
    lda supply_names,x
    sta tip_name,y
    inx
    iny
    cpy #14
    bcc -
    ldx #31
-
    lda #32
    sta tip_line,x
    lda #1
    sta tip_line+$9400,x
    dex
    bpl -
    lda tip
    cmp #164
    bcs tip_drink
    lda #43
    sta tip_line
    lda #49
    sta tip_line+1
    lda tip
    and #3
    tax
    beq +
    lda #48
-
    sta tip_line+1,x
    dex
    bne -
+
    lda tip
    and #3
    tay
    ldx #0
-
    lda gold_word,x
    sta tip_line+2,y
    iny
    inx
    cpx #5
    bcc -
    rts
tip_drink:
    ldx #0
    cmp #164
    beq +
    inx
+
    lda heal_size,x
    jsr two_digits
    stx tip_line+1
    sta tip_line+2
    lda #43
    sta tip_line
    lda #8
    ldx tip
    cpx #164
    beq +
    lda #13
+
    sta tip_line+4
    lda #16
    sta tip_line+5
    rts
supply_index: !byte 0,0,0,0,14,28
supply_names: !scr "gold          ","health potion ","mana potion   "
; Elite IDs are 32 apart. Probe only eight rectangles, and only for
; the matching species on the current floor. The snapped aim point is
; shared with both direct hits and cardinal aim assistance.
elite_hint:
    sec
    sbc #11
    cmp a_size,x
    bne ordinary_hint
    lda aim_x
    lsr
    lsr
    lsr
    clc
    adc coarse_x
    sta g_tmp
    lda aim_y
    lsr
    lsr
    lsr
    clc
    adc coarse_y
    tay
elite_probe:
    lda g_tmp
    sec
    sbc a_x,x
    cmp a_size,x
    bcs probe_next
    tya
    sec
    sbc a_y,x
    cmp a_size,x
    bcs probe_next
    lda enemy_hp,x
    bne named_elite
probe_next:
    txa
    clc
    adc #32
    tax
    bcc elite_probe
ordinary_hint:
    lda mouse_target
    jmp hud_compare
named_elite:
    jsr elite_index
    ora #32
    cmp hud_target
    beq elite_name_done
    jsr hud_message
    ; All elites on a floor use the same 8-byte species label.
    lda mouse_target
    sec
    sbc #12
    asl
    asl
    asl
    tax
    ldy #0
-
    lda species_text,x
    sta $440a,y
    inx
    iny
    cpy #8
    bne -
elite_name_done:
    rts
hover_end:
