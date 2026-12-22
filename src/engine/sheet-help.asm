; SPACE cancels the pending swap or level draft. The town bag belongs
; to the counter, so leaving the fitting screen returns there.
close_sheets:
    lda panel
    beq neither_sheet
    cmp #7
    beq close_edit
    cmp #4
    bcs neither_sheet
close_edit:
    lda fitting
    beq +
    jsr back_to_shop
    sec
    rts
+
    lda #0
    jsr panel_open
    sec
    rts
neither_sheet:
    clc
    rts

; Stats occupy two equal columns in rows 12-16. Use a separate range
; of tip IDs so leaving a stat restores the correct panel title.
sheet_hint:
    lda panel
    and #1
    beq badge_fallback
    lda ui_x
    cmp #16
    bcs badge_fallback
    lda ui_y
    sec
    sbc #12
    cmp #5
    bcs badge_fallback
    asl
    ldy ui_x
    cpy #8
    adc #$c0
    rts
badge_fallback:
    jmp badge_hint
stat_tip:
    jsr restore_tips
    lda tip_new
    sta tip
    and #15
    tax
    ldy #39
    lda #32
-
    sta tip_name,y
    dey
    bpl -
    lda stat_offsets,x
    tax
    ldy #0
-
    lda stat_words,x
    beq +
    sta tip_name,y
    inx
    iny
    bne -
+
    rts
stat_offsets:
    !byte hint_str-stat_words,hint_int-stat_words,hint_dex-stat_words,hint_con-stat_words
    !byte hint_mel-stat_words,hint_def-stat_words,hint_bow-stat_words,hint_spl-stat_words
    !byte hint_fir-stat_words,hint_reg-stat_words
stat_words:
hint_str: !scr "str  +1 melee damage per 8",0
hint_int: !scr "int  magic and mana regen",0
hint_dex: !scr "dex  +1 bow damage per 8",0
hint_con: !scr "con  hp, regen and resist",0
hint_mel: !scr "mel  melee damage per hit",0
hint_def: !scr "def  physical protection",0
hint_bow: !scr "bow  bolt/twin bonus",0
hint_spl: !scr "spl  extra spell damage",0
hint_fir: !scr "fir  fire damage blocked",0
hint_reg: !scr "reg  hp per 4 seconds",0
!if *-stat_words > 256 { !error "Stat text index overflow" }
