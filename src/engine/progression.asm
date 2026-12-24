; Level and permanent attributes belong to the campaign, not the floor.
; Keep the four proposed values isolated from both the committed values
; and the derived combat ratings until the player confirms all five.
char_level: !byte 1
xp: !word 0
unspent: !byte 0
permanent: !fill 4,4
draft: !fill 4,0
draft_left: !byte 0
stat_limit: !byte 0
old_sheet: !byte 0
; Rows indexed by floor 1..16. Keep roughly the same total campaign
; XP while moving the reward toward the larger, riskier targets.
xp_by_size:
!for base,0,2 {
    !set start = [1,2,4][base]
    !set rise = [9,19,36][base]
    !for n,0,15 { !byte start+(rise*n+7)/14 }
}
xp_row: !byte 0,0,16,32
MAX_LEVEL = 32
reset_progress:
    jsr reset_floor_events
    lda #1
    sta char_level
    lda #0
    sta xp
    sta xp+1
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

; XP targets grow by 15% per level, rounded once from 54 * 1.15^n.
; An elite can cross more than one threshold, even on a single kill.
xp_targets:
    !word 54,62,71,82,94,109,125,144,165,190,218,251,289,332,382,439,505,581,668,769,884,1016,1169,1344,1546,1778,2044,2351,2704,3109,3575
    !word 0
xp_target: !word 0
xp_scaled: !word 0
xp_segments: !byte 0
gain_xp:
    lda char_level
    cmp #MAX_LEVEL
    bcc +
    rts
+
    ldx a_actor
    ldy a_size,x
    lda xp_row,y
    clc
    adc depth
    tay
    jsr elite_xp
    clc
    adc xp
    sta xp
    bcc +
    inc xp+1
+
test_target:
    jsr load_target
    lda xp
    sec
    sbc xp_target
    tay
    lda xp+1
    sbc xp_target+1
    bcc xp_meter
    sty xp
    sta xp+1
    inc unspent
    inc char_level
    lda char_level
    cmp #MAX_LEVEL
    bcc test_target
xp_meter:
    jsr load_target
    ; 18 * 3576 fits in a word. Divide only when the award changes.
    lda xp
    sta xp_scaled
    lda xp+1
    sta xp_scaled+1
    ldx #3
-
    asl xp_scaled
    rol xp_scaled+1
    dex
    bne -
    clc
    lda xp_scaled
    adc xp
    sta xp_scaled
    lda xp_scaled+1
    adc xp+1
    sta xp_scaled+1
    asl xp_scaled
    rol xp_scaled+1
    ldx #0
-
    sec
    lda xp_scaled
    sbc xp_target
    tay
    lda xp_scaled+1
    sbc xp_target+1
    bcc +
    sta xp_scaled+1
    sty xp_scaled
    inx
    cpx #18
    bcc -
+
    stx xp_segments
    ldx #17
-
    lda #$b0
    cpx xp_segments
    bcs +
    lda #$e0
+
    sta HUD_SCREEN+167,x
    dex
    bpl -
    ; Keep the button in a single bottom-row bitmap cell. Color RAM
    ; isn't used in this band. Blink the whole cell via the screen byte.
    ldx #7
-
    lda plus_frame,x
    sta HUD_BITMAP+1480,x
    dex
    bpl -
blink_upgrade:
    lda unspent
    beq +
    lda step_count
    and #16
    beq +
    lda #$70
+
    sta HUD_SCREEN+185
xp_done:
    rts
plus_frame: !byte $ff,$81,$99,$bd,$bd,$99,$81,$ff

load_target:
    lda char_level
    asl
    tax
    lda xp_targets-2,x
    sta xp_target
    lda xp_targets-1,x
    sta xp_target+1
    rts
level_button:
    jsr load_target
    lda char_level
    jsr two_digits
    stx level_line+2
    sta level_line+3
    lda xp
    ldy xp+1
    jsr decimal4
    ldx #3
-
    lda digits4,x
    sta level_line+7,x
    dex
    bpl -
    lda xp_target
    ldy xp_target+1
    jsr decimal4
    ldx #3
-
    lda digits4,x
    sta level_line+12,x
    dex
    bpl -
    ldy #15
-
    lda char_level
    cmp #MAX_LEVEL
    bne +
    lda max_line,y
    jmp write_level
+
    lda level_line,y
write_level:
    sta (dstptr),y
    dey
    bpl -
    lda unspent
    bne +
    rts
+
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
level_line: !scr "lv00 xp    /    "
max_line: !scr "lv32  max level "
level_action: !scr "+level up+"
start_edit:
    lda unspent
    bne +
    rts
+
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
    stx health_text+14
    sta health_text+15
    lda max_mp
    sec
    sbc #100
    jsr two_digits
    stx mana_text+15
    sta mana_text+16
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
