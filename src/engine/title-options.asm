; The game loop and raster IRQs have not started yet. Use the regular
; option controls and renderer on an unsplit text display in bank 1.
; Restore the prepared matrix and ink before resuming the bitmap. All
; scratch and code in $9000..$9bff becomes floor RAM after the title.
title_options:
    lda #0
    sta $d011
    sta $d015                 ; disable the outline before changing VIC banks
    tax
-
!for page,0,3 {
    lda $4400+256*page,x
    sta $9400+256*page,x
    lda $d800+256*page,x
    sta $9800+256*page,x
    lda #32
    sta $4400+256*page,x
    lda #1
    sta $d800+256*page,x
}
    inx
    bne -
    lda $dd00
    and #$fc
    ora #2
    sta $dd00
    lda #$12
    sta $d018
    lda #1
    sta $d027
    jsr mouse_init
    lda #4
    sta panel_last            ; require release after opening via Esc
title_settings:
    lda #4
    jsr panel_open
title_redraw:
    ; The same 32 by 18 hit area starts at character (4,2) in game.
    lda #0
    sta ui_line
-
    ldx ui_line
    lda title_screen_lo,x
    sta dstptr
    sta map_a
    lda title_screen_hi,x
    sta dstptr+1
    clc
    adc #$94
    sta map_a+1
    jsr options_row
    inc ui_line
    lda ui_line
    cmp #18
    bne -
    ; Saving and restarting are unavailable until a campaign starts.
    lda panel
    cmp #4
    bne +
    ldx #15
-
    lda title_options_name,x
    sta $4400+3*40+12,x
    lda #32
    sta $4400+5*40+12,x      ; Load is only offered via F5 on the title
    lda title_new,x
    sta $4400+13*40+12,x
    lda title_back,x
    sta $4400+15*40+12,x
    dex
    bpl -
+
    lda #$1b
    sta $d011
title_menu_wait:
    bit $d011
    bpl title_menu_wait
-
    bit $d011
    bmi -
    jsr audio_tick
    jsr mouse_read
    lda #255
    sta $dc02
    jsr scan_panels
    lda #$40
    sta $dc00
    lda #$c0
    sta $dc02
    jsr mouse_publish
title_menu_poll:
    lda panel_keys
    and #4
    beq +
    lda panel
    cmp #5
    bne title_menu_close
    jmp title_settings
+
    lda mouse_click
    beq title_menu_wait
    jsr ui_probe
    lda ui_y
    bmi title_menu_wait
    ldx ui_x
    cpx #7
    bcc title_menu_wait
    cpx #25
    bcs title_menu_wait
    ldx panel
    cpx #5
    beq title_menu_click
    cmp #5
    bcc title_menu_wait
    cmp #11
    beq title_menu_begin
    cmp #13
    beq title_menu_close
title_menu_click:
    jsr menu_click
    jmp title_redraw
title_menu_begin:
    lda #2
    sta title_key
title_menu_close:
    lda #0
    sta panel
    sta panel_last
    sta panel_keys
    sta repaint
    sta mouse_ready
    sta $d011
    sta $d015
    tax
-
!for page,0,3 {
    lda $9400+256*page,x
    sta $4400+256*page,x
    lda $9800+256*page,x
    sta $d800+256*page,x
}
    inx
    bne -
    lda $dd00
    and #$fc
    ora #1
    sta $dd00
    lda #$38
    sta $d018
    lda #$3b
    sta $d011
    lda #$ff
    sta title_last             ; swallow any click used to leave settings
    jmp title_paddles

title_screen_lo: !for r,2,19 { !byte <($4404+40*r) }
title_screen_hi: !for r,2,19 { !byte >($4404+40*r) }
title_options_name: !scr  "   daemon c64   "
title_new:          !scr " new game       "
title_back:         !scr " back to title  "
