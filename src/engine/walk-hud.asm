; The first 20 characters of the header are temporary. The rest holds the
; selected power and the second line always retains the room and size.
hud_target: !byte 0
hud_time: !byte 0
hud_value: !byte 255
hud_empty:
    ; Keep the warning visible even when the pointer remains on a slot.
    lda #19
    bne hud_message
hud_hover:
    lda hud_target
    cmp #19
    bne +
    lda hud_time
    bne hud_countdown
+
    lda mouse_target
    cmp hud_target
    beq hud_countdown
    sta hud_target
    cmp #0
    bne hud_message
hud_countdown:
    lda hud_time
    beq hud_done
    dec hud_time
    beq hud_restore
    ; Keep a displayed number current if regeneration or H/J changes it.
    lda hud_target
    cmp #7
    beq hud_number
    cmp #8
    beq hud_number
hud_done:
    rts
hud_restore:
    ldx #19
-
    lda title,x
    sta $4400,x
    dex
    bpl -
    rts

hud_message:
    ; Entry triggers a single half-second label. Re-enter to show again.
    sta hud_target
    tax
    lda #HALF_SECOND
    sta hud_time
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
hud_text_lo: !for i,0,19 { !byte <(hud_messages+20*i) }
hud_text_hi: !for i,0,19 { !byte >(hud_messages+20*i) }
hud_messages:
    !scr "                    "
    !scr "bolt        mana    "
    !scr "twin        mana    "
    !scr "fan         mana    "
    !scr "cross       mana    "
    !scr "diagonal    mana    "
    !scr "nova        mana    "
    !scr "health      / 100   "
    !scr "mana        / 100   "
    !scr "dungeon map         "
    !scr "stone wall          "
    !scr "knight              "
    !scr "goblin              "
    !scr "skeleton            "
    !scr "dragon              "
    !scr "gold                "
    !scr "shield              "
    !scr "potion              "
    !scr "sword               "
    !scr "not enough mana     "
!if * != hud_messages+400 { !error "Unexpected tooltip width" }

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
    ldy health,x
    lda orb_level,y
    cmp orb_rows,x
    beq orb_skip
    bcc orb_drain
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
