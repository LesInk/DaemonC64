; All destructive actions share one confirmation. A load warns that
; accepting it will discard the current unsaved progress.
; Only Sell All returns to the counter when cancelled.
ask_save:
    lda #1
    bne confirm_action
ask_restart:
    lda #0
confirm_action:
    sta save_prompt
    asl
    asl
    asl
    asl
    tay
    ldx #0
-
    lda confirm_action_text,y
    sta menu_text+144,x
    iny
    inx
    cpx #16
    bcc -
    lda #5
    jsr panel_open
    lda save_prompt
    cmp #5
    bne +
    ldx #39
-
    lda load_warning,x
    sta $4400,x
    dex
    bpl -
+
    rts
confirm_action_text: !scr "  yes  restart  "," yes  overwrite "
    !scr  " yes  sell all  "," yes  exit vice "," use alt+q quit "
    !scr  " yes  load game "
load_warning: !scr "unsaved progress will be lost esc cancel"
cancel_confirm:
    lda save_prompt
    cmp #2
    bne +
    jmp open_counter
+
    lda #4
    jmp panel_open
exit_vice:
    ; The launcher enables VICE's write-only debug cartridge. Zero
    ; requests a successful process exit. Stock machines keep running.
    lda #0
    sta $d7ff
    lda #4
    jmp confirm_action
save_status:
    lda disk_result
    cmp #3
    bne +
    ; The record is valid and disk_pause has restored the borrowed
    ; system RAM. Initialize the shop exactly as on a successful F5.
    jmp init_campaign
+
    ; Compare after setting the default index. LDX changes Z.
    ldx #0
    cmp #1
    beq +
    ldx #16
    lda save_prompt
    cmp #5
    bne +
    ldx #32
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
