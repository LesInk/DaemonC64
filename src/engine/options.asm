; Buttons use the same screen rows for text and hit testing.
menu_click:
    lda ui_x
    cmp #7
    bcc outside_button
    cmp #25
    bcc +
outside_button:
    rts
+
    ldy ui_y
    lda ui_y
    ldx panel
    cpx #5
    bne menu_main
    cmp #6
    bcc outside_button
    cmp #9
    bcc accept_action
    cmp #12
    bcs outside_button
    lda #4
    jmp panel_open
accept_action:
    lda save_prompt
    beq accept_reset
    inc save_request
    lda #4
    jmp panel_open
accept_reset:
    lda #0
    sta restore_seed
    ; Do not charge the first two overlay rows to the reset frame.
    jsr new_adventure
    lda #254
    sta repaint
    rts
menu_main:
    cpy #1
    bne +
    jmp ask_save
+
    lda button_rows,y
    cmp #15
    beq menu_resume
    cmp #12
    beq menu_restart
    cmp #9
    beq menu_smooth
    cmp #6
    beq menu_music
    cmp #3
    bne menu_done
    lda ui_x
    cmp #16
    bcs louder
    lda master
    beq menu_done
    dec master
    jmp update_level
louder:
    lda master
    cmp #11
    bcs menu_done
    inc master
update_level:
    lda music_volume
    ldx music_on
    bne +
    lda #0
+
    jsr set_volume
    jmp redraw
menu_smooth:
    lda smooth
    eor #1
    sta smooth
    jmp redraw
menu_music:
    lda music_on
    eor #1
    sta music_on
    jsr sound_pause
    lda #1
    sta music_clock
    jmp update_level
menu_restart:
    jmp ask_restart
menu_resume:
    lda panel_back
    jmp panel_open
menu_done:
    rts
button_rows: !byte 0,0,3,3,3,6,6,6,9,9,9,12,12,12,15,15,15,0
difficulty: !byte 1
options_end:
