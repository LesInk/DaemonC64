; Permanent hover text yields only to brief priority events.
hud_target: !byte 0
hud_time: !byte 0
hud_value: !byte 255
hud_empty:
    lda hud_time
    bne hud_done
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
    lda hud_time
    beq +
    dec hud_time
    bne hud_done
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
    ldy #19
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

; Labels are screen codes in a fixed-width table. Digits start at column 8.
hud_text_lo: !for i,0,29 { !byte <(hud_messages+20*i) }
hud_text_hi: !for i,0,29 { !byte >(hud_messages+20*i) }
hud_messages:
    !scr "wasd move   1-6 pick"
    !scr "bolt        mana    "
    !scr "twin        mana    "
    !scr "fan         mana    "
    !scr "cross       mana    "
    !scr "diagonal    mana    "
    !scr "nova        mana    "
    !scr "health      / 20    "
    !scr "mana        / 100   "
    !scr "dungeon map         "
    !scr "cindermaw hp 000    "
    !scr "knight              "
    !scr "goblin              "
    !scr "skeleton            "
    !scr "dragon              "
    !scr "gold                "
    !scr "shield              "
    !scr "health potion       "
    !scr "sword               "
    !scr "not enough mana     "
    !scr "mana potion         "
    !scr "stairs up           "
    !scr "stairs down         "
    !scr "+1 gold             "
    !scr "fallen  return: rise"
    !scr "map   m to close    "
    !scr "equipment           "
    !scr "burning ground      ","portal to town      "
    !scr "paused  move to play"
!if * != hud_messages+600 { !error "Unexpected tooltip width" }

; Keep values and presentation independent. Each update paints at most
; one scanline of each bulb. The outline and other HUD pixels stay intact.
orb_rows: !byte 0,0
orb_init:
    jsr orb_step
    lda orb_rows
    cmp #25
    bne orb_init
    rts
orb_step:
    ldx #1
orb_next:
    ldy orb_rows,x
    lda health,x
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
    bcc +
    jmp orb_skip
+
    ldy orb_rows,x
    inc orb_rows,x
    jsr orb_address
!for i,0,3 {
    lda orb_full0+50*i,y
    sty g_tmp
    ldy #8*i
    sta (dstptr),y
    ldy g_tmp
}
    jmp orb_skip
orb_lower:
    cpy #0
    beq orb_skip
    cpx #0
    bne +
    cmp hp_scale-1,y
    jmp orb_compare
+
    cmp mp_scale-1,y
orb_compare:
    beq orb_drain
    bcs orb_skip
orb_drain:
    dec orb_rows,x
    ldy orb_rows,x
    jsr orb_address
!for i,0,3 {
    lda orb_empty0+50*i,y
    sty g_tmp
    ldy #8*i
    sta (dstptr),y
    ldy g_tmp
}
orb_skip:
    dex
    bmi +
    jmp orb_next
+
    rts
orb_address:
    cpx #0
    bne +
    lda health_lo,y
    sta dstptr
    lda health_hi,y
    sta dstptr+1
    rts
+
    lda mana_lo,y
    sta dstptr
    lda mana_hi,y
    sta dstptr+1
    rts
