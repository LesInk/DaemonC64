; Level and permanent attributes belong to the campaign, not the floor.
; Keep the four proposed values isolated from both the committed values
; and the derived combat ratings until the player confirms all five.
char_level: !byte 1
xp: !byte 0
unspent: !byte 0
permanent: !fill 4,4
draft: !fill 4,0
draft_left: !byte 0
stat_limit: !byte 0
old_sheet: !byte 0
xp_by_size: !byte 0,1,2,4
MAX_LEVEL = 32
XP_STEP = 18
reset_progress:
    jsr reset_floor_events
    lda #1
    sta char_level
    lda #0
    sta xp
    sta unspent
    lda #4
    ldx #3
-
    sta permanent,x
    dex
    bpl -
    lda #2
    sta scrolls
    jsr scroll_digit
    jmp xp_meter

; Called once on retiring a lethal flash. Retain overflow and bank
; separate five-point batches even when the player defers allocation.
gain_xp:
    lda char_level
    cmp #MAX_LEVEL
    bcs xp_done
    ldx a_actor
    ldy a_size,x
    lda xp
    clc
    adc xp_by_size,y
    cmp #XP_STEP
    bcc +
    sbc #XP_STEP
    inc unspent
    inc char_level
    ldx char_level
    cpx #MAX_LEVEL
    bcc +
    lda #XP_STEP
+
    sta xp
xp_meter:
    ldx #XP_STEP-1
-
    lda #$b0
    cpx xp
    bcs +
    lda #$e0
+
    sta HUD_SCREEN+167,x
    dex
    bpl -
    ; A gold plus next to the bar means a batch is waiting on C.
    lda #$70
    sta HUD_SCREEN+185
    lda #0
    ldx unspent
    beq +
    lda #$10
+
    sta HUD_BITMAP+1482
    sta HUD_BITMAP+1483
    sta HUD_BITMAP+1485
    sta HUD_BITMAP+1486
    cmp #0
    beq +
    lda #$7c
+
    sta HUD_BITMAP+1484
xp_done:
    rts

level_button:
    lda char_level
    jsr two_digits
    stx level_line+3
    sta level_line+4
    lda xp
    jsr two_digits
    stx level_line+9
    sta level_line+10
    ldy #13
-
    lda level_line,y
    sta (dstptr),y
    dey
    bpl -
    lda unspent
    beq xp_done
    ldy #15
-
    lda level_action-6,y
    sta (dstptr),y
    lda #7
    sta (map_a),y
    dey
    cpy #6
    bcs -
    rts
level_line: !scr "lv 00 xp 00/18"
level_action: !scr "+level up+"
start_edit:
    lda unspent
    beq xp_done
    lda panel
    sta old_sheet
    lda char_level
    asl
    clc
    adc char_level
    sta stat_limit
    lda #5
    sta draft_left
    ldx #3
-
    lda permanent,x
    sta draft,x
    dex
    bpl -
    lda #7
    jmp panel_open

; These modal panels have no equipment hit boxes. C closes the character
; side. ESC goes back to the sheet. Neither path writes the draft.
special_input:
    cmp #8
    bne +
    jmp win_input
+
    lda panel_keys
    and #1
    beq ++
    lda fitting
    beq +
    jmp back_to_shop
+
    lda old_sheet
    and #2
    jmp panel_open
++
    lda panel_keys
    and #4
    bne edit_cancel
    lda mouse_click
    beq edit_done
    jsr ui_probe
    ldx ui_x
    cpx #8
    bcc edit_done
    cpx #24
    bcs edit_done
    lda ui_y
    cmp #13
    bcc edit_stat
    cmp #16
    bcs edit_done
    cpx #16
    bcs edit_cancel
    lda draft_left
    bne edit_deny
    ldx #3
-
    lda draft,x
    sta permanent,x
    dex
    bpl -
    dec unspent
    jsr xp_meter
    lda old_sheet
    jsr panel_open
    lda #128
    sta repaint
edit_done:
    rts
edit_cancel:
    lda old_sheet
    jmp panel_open
edit_stat:
    sec
    sbc #4
    cmp #8
    bcs edit_done
    lsr
    tax
    lda ui_x
    cmp #13
    bcc edit_done
    cmp #16
    bcc edit_sub
    cmp #20
    bcc edit_done
    cmp #23
    bcs edit_done
    lda draft_left
    beq edit_deny
    lda draft,x
    cmp stat_limit
    bcs edit_deny
    inc draft,x
    dec draft_left
    jmp redraw
edit_sub:
    lda draft,x
    cmp permanent,x
    beq edit_deny
    dec draft,x
    inc draft_left
    jmp redraw
edit_deny:
    jmp deny

special_row:
    ldy #0
    jsr clear_half
    ldy #16
    jsr clear_half
    ldx ui_line
    lda panel
    cmp #8
    bne +
    jmp win_row
+
    cpx #2
    bne +
    lda draft_left
    ora #48
    sta edit_lines+7
    lda stat_limit
    jsr two_digits
    stx edit_lines+14
    sta edit_lines+15
    lda #0
    jmp center_text
+
    cpx #14
    bne +
    lda #5
    jmp center_text
+
    txa
    sec
    sbc #4
    cmp #8
    bcs +
    lsr
    bcc ++
+
    rts
++
    adc #1
    jsr center_text
    lda ui_line
    lsr
    tax
    lda draft-2,x
    jsr two_digits
    ldy #18
    sta (dstptr),y
    dey
    txa
    sta (dstptr),y
    lda #7
    ldy #14
    sta (map_a),y
    ldy #21
    sta (map_a),y
    rts
center_text:
    asl
    asl
    asl
    asl
    tax
    ldy #8
-
    lda edit_lines,x
    sta (dstptr),y
    lda #3
    sta (map_a),y
    inx
    iny
    cpy #24
    bcc -
    rts
edit_title: !scr "level up     base stats    c to discard "
edit_lines:
    !scr "points 5  max 00"
    !scr " str (-) 00 (+) "
    !scr " int (-) 00 (+) "
    !scr " dex (-) 00 (+) "
    !scr " con (-) 00 (+) "
    !scr " ( ok ) (cancel)"

cap_numbers:
    lda max_hp
    jsr two_digits
    stx hud_messages+7*20+14
    sta hud_messages+7*20+15
    lda max_mp
    sec
    sbc #100
    jsr two_digits
    stx hud_messages+8*20+15
    sta hud_messages+8*20+16
    rts
two_digits:
    ldx #48
-
    cmp #10
    bcc +
    sbc #10
    inx
    bne -
+
    adc #48
    rts
