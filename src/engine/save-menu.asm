; Use the existing two-button confirmation. Both actions replace data,
; so Escape or Cancel always returns to options without doing either.
ask_save:
    lda #1
    bne confirm_action
ask_restart:
    lda #0
confirm_action:
    sta save_prompt
    tax
    ldy #0
    cpx #0
    beq +
    ldy #16
+
    ldx #0
-
    lda confirm_action_text,y
    sta menu_text+112,x
    iny
    inx
    cpx #16
    bcc -
    lda #5
    jmp panel_open
confirm_action_text: !scr "  yes  restart  "," yes  overwrite "
save_status:
    lda disk_result
    cmp #1
    ldx #0
    beq +
    ldx #16
+
    ldy #0
-
    lda status_copy,x
    sta $4409,y
    inx
    iny
    cpy #16
    bne -
    rts
status_copy: !scr "saved  cinder05 ","drive 8 error   "
