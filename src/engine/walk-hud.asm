; Permanent hover text yields only to brief priority events.
hud_value: !byte 255
hud_empty:
    lda hud_time
    ora blast_alert
    beq +
    rts
+
    lda #19
hud_notice:
    pha
    lda #0
    jsr inspect
    pla
    ldx #HALF_SECOND
    stx hud_time
    jmp hud_message
hud_hover:
    lda map_mode
    beq +
    lda #25
    bne hud_compare
+
    lda health
    bne +
    jsr inspect
    lda #24
    bne hud_compare
+
    lda blast_alert
    beq +
    lda #0
    sta hud_time
    jsr inspect
    lda #36
    bne hud_compare
+
    lda hud_time
    beq +
    dec hud_time
    bne hud_done
+
    lda eruption
    beq +
    lda #31
    bne hud_compare
+
    jsr floor_hint
    beq +
    jmp inspect
+
    jsr inspect
    lda mouse_target
    bne +
    ldx game_started
    bne hud_compare
    lda #29
    bne hud_compare
+
    cmp #12
    bcc hud_compare
    cmp #15
    bcs hud_compare
    ldx elite_slot
    bmi +
    jmp elite_hint
+
    cmp #14
    bne hud_compare
    ldx ground_hover
    cpx #44
    bcc hud_compare
    cpx #60
    bcs hud_compare
    jmp boss_hint
hud_compare:
    cmp hud_target
    bne hud_message
    cmp #7
    beq hud_number
    cmp #8
    beq hud_number
hud_done:
    rts
hud_message:
    sta hud_target
    tax
    lda #255
    sta hud_value
    lda hud_text_lo,x
    sta srcptr
    lda hud_text_hi,x
    sta srcptr+1
    ldy hud_width,x
    cpy #20
    bcs +
    lda #32
-
    sta $4400,y
    iny
    cpy #20
    bcc -
    ldy hud_width,x
+
    dey
    bmi hud_done
-
    lda (srcptr),y
    sta $4400,y
    dey
    bpl -
    lda hud_target
    beq hud_done
    cmp #7
    bcc hud_cost
    cmp #9
    bcs hud_done
hud_number:
    ldx health
    cmp #7
    beq +
    ldx mana
+
    cpx hud_value
    beq hud_done
    stx hud_value
    txa
    jmp hud_digits
hud_cost:
    tax
!for i,0,3 {
    lda mana_text+i
    sta $440c+i
}
    lda mana_cost-1,x
hud_digits:
    ; Right-align decimal text, including zero. Values are capped at 100.
    ldx #32
    cmp #100
    bcc +
    ldx #49
    sbc #100
+
    stx $4408
    ldx #48
-
    cmp #10
    bcc +
    sbc #10
    inx
    bne -
+
    adc #48
    sta $440a
    cpx #48
    bne +
    lda $4408
    cmp #32
    bne +
    ldx #32
+
    stx $4409
    rts

; One shared set of screen-code strings. Blank entries are supplied by
; inspect/supply_tip. The assembler derives widths from consecutive
; addresses and reserves eight bytes for each changing species name.
!set hud_list = []
!macro hud_label {
    !set hud_list = hud_list + [*]
}
    +hud_label : !scr "wasd move   1-6 pick"
    +hud_label : !scr "bolt    "
    +hud_label : !scr "twin    "
    +hud_label : !scr "fan     "
    +hud_label : !scr "cross   "
    +hud_label : !scr "frost   "
    +hud_label : !scr "nova    "
health_text:
    +hud_label : !scr "health      / 20"
mana_text:
    +hud_label : !scr "mana        / 100"
    +hud_label : !scr "dungeon map"
boss_text:
    +hud_label : !scr "daemon hp "
boss_digits: !scr "000 p1"
    +hud_label : !scr "knight"
species_text:
    +hud_label : !scr "goblin  "
    +hud_label : !scr "skeleton"
    +hud_label : !scr "dragon  "
    +hud_label
    +hud_label
    +hud_label
    +hud_label
    +hud_label : !scr "not enough mana"
    +hud_label
    +hud_label : !scr "stairs up"
    +hud_label : !scr "stairs down"
    +hud_label : !scr "+1 gold"
    +hud_label
!if DEVELOPMENT { !scr "fallen  return: rise" } else { !scr "dead  return to town" }
    +hud_label : !scr "map   m to close"
    +hud_label : !scr "equipment"
    +hud_label : !scr "burning ground"
    +hud_label : !scr "portal to town"
arrival_text:
    +hud_label : !scr "paused  move to play"
    +hud_label : !scr "slay both giants"
    +hud_label : !scr "move! ground fire"
    +hud_label : !scr "burning"
    +hud_label : !scr "vampiric"
    +hud_label : !scr "explosive"
    +hud_label : !scr "enchanted"
    +hud_label : !scr "blast! move away"
    +hud_label
!if len(hud_list) != 38 { !error "HUD message count" }
hud_text_lo: !for i,0,36 { !byte <hud_list[i] }
hud_text_hi: !for i,0,36 { !byte >hud_list[i] }
hud_width:   !for i,0,36 { !byte hud_list[i+1]-hud_list[i] }

; Keep values and presentation independent. Each update paints at most
; one scanline of each bulb. The outline and other HUD pixels stay intact.
orb_rows: !byte 0,0
; A restored character can start below maximum health. A bounded pass
; fills both bulbs to their actual level, including a half-empty save.
orb_init:
    lda #25
-
    pha
    jsr orb_step
    pla
    sec
    sbc #1
    bne -
    rts
; A stable bulb costs a compare and a return until either its resource
; or maximum changes. $ff is outside both ranges (20+2*31, 100+4*31).
; While a row is moving, keep the cache invalid even if damage or
; regeneration reverses it before the next update.
orb_stable: !byte $ff,$ff
orb_offset: !byte 8,224
orb_step:
    ldx #1
    jsr orb_next
    ldx #0
orb_next:
    lda health,x
    cmp orb_stable,x
    bne +
    rts
+
    ldy orb_rows,x
    ; Compare current resource with both ends of the row interval.
    ; At zero the lower bound is implicit. The maximum is scale[25].
    cpx #0
    bne test_mana
    cmp hp_scale,y
    beq orb_lower
    bcc orb_lower
    bcs orb_raise
test_mana:
    cmp mp_scale,y
    beq orb_lower
    bcc orb_lower
orb_raise:
    cpy #25
    bcs orb_done
    inc orb_rows,x
    lda #25                    ; full rows follow empty rows in each column
    bne orb_paint
orb_lower:
    cpy #0
    beq orb_done
    cpx #0
    bne +
    cmp hp_scale-1,y
    bcc orb_drain
    beq orb_drain
    bcs orb_done
+
    cmp mp_scale-1,y
    beq orb_drain
    bcc orb_drain
orb_done:
    sta orb_stable,x
    rts
orb_drain:
    dec orb_rows,x
    dey
    lda #0
orb_paint:
    ; Use the same 40 bitmap scanline addresses as the minimap. The
    ; reservoirs rise from scanline 34 to 10, at byte offsets 8 and 224.
    sty g_tmp
    clc
    adc g_tmp
    pha
    lda #$ff
    sta orb_stable,x
    lda #34
    sec
    sbc g_tmp
    tay
    lda bitmap_row_lo,y
    clc
    adc orb_offset,x
    sta dstptr
    lda bitmap_row_hi,y
    adc #0
    sta dstptr+1
    pla
    tax
!for i,0,3 {
    lda orb_empty0+50*i,x
    ldy #8*i
    sta (dstptr),y
}
    rts
