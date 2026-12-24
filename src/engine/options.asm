; Match the list in panels.asm. Clicks in the blank rows do nothing.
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
    jmp cancel_confirm
accept_action:
    lda save_prompt
    beq accept_reset
    cmp #2
    beq accept_sale
    bcc accept_disk
    cmp #5
    bne accept_exit
accept_disk:
    sta save_request
    lda #4
    jmp panel_open
accept_sale:
    jmp sell_bag
accept_exit:
    jmp exit_vice
accept_reset:
    lda #0
    sta restore_seed
    ; Do not charge the first two overlay rows to the reset frame.
    jsr new_adventure
    lda #254
    sta repaint
    rts
menu_main:
    cmp #1
    bne +
    jmp ask_save
+
    cmp #3
    bne +
    lda #5
    jmp confirm_action
+
    cmp #15
    bne +
    lda #3
    jmp confirm_action
+
    cmp #13
    beq menu_resume
    cmp #11
    beq menu_restart
    cmp #9
    beq menu_smooth
    cmp #7
    beq menu_music
    cmp #5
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
difficulty: !byte 1
menu_toggle:
    lda music_on
    cpx #3
    beq menu_check
    cpx #4
    bne menu_done
    lda smooth
menu_check:
    ldx #0
    cmp #0
    beq +
    ldx #3
+
    ldy #20
-
    lda toggle_text,x
    sta (dstptr),y
    lda #3
    sta (map_a),y
    inx
    iny
    cpy #23
    bne -
    rts
toggle_text: !scr "offon "
options_end:
