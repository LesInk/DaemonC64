; All code and art here are inside the initially empty 16K world.
; Once play begins the generator can overwrite every byte. No title
; assets, floor data or gameplay code are fetched from a drive.
opening:
    ; engine_init has returned for good. Reuse its first 256 bytes for
    ; the save checks before the title and world share the same RAM.
    ldx #0
-
    lda validation_image,x
    sta engine_init,x
    inx
    bne -
    jsr sound_init
    jsr town_theme
    lda #0
    sta $d011
    lda $dd00
    and #$fc
    ora #1
    sta $dd00
    lda #$38                 ; VIC bank 2, screen $8c00, bitmap $a000
    sta $d018
    lda #$3b
    sta $d011
    lda #$ff
    sta $dc02
    lda #$fe
    sta $dc00
    lda #0
    jsr title_message
    lda #1
    jsr title_message
    lda #6
    jsr title_message
    jsr show_mode
title_wait:
    bit $d011
    bpl title_wait
-
    bit $d011
    bmi -
    jsr audio_tick
title_poll:
    ; RUN/STOP (Esc in VICE) and the C64 left arrow open settings.
    lda #$7f
    sta $dc00
    lda $dc01
    eor #$ff
    and #$82
    beq +
    lda #$80
+
    sta title_esc
    lda #$fe
    sta $dc00
    lda $dc01
    eor #255
    and #$72                 ; Return, fire/F1, F3 or F5
    ora title_esc
    tax
    eor title_last
    stx title_last
    and title_last
    ora title_key
    tax
    beq title_wait
    lda #0
    sta title_key
    txa
    bpl +
    jsr title_options
    jmp title_wait
+
    and #$20
    beq +
    inc difficulty
    lda difficulty
    cmp #3
    bcc title_difficulty
    lda #0
    sta difficulty
title_difficulty:
    jsr show_mode
    jmp title_wait
+
    txa
    and #$40
    beq title_accept
    jsr read_game
    bcc title_accept
    lda #5
    jsr title_message
    jmp title_wait
title_accept:
    lda #0
    sta $dc02
    sta $d011
    lda $dd00
    and #$fc
    ora #2
    sta $dd00
    lda #$12
    sta $d018
    rts
show_mode:
    lda difficulty
    clc
    adc #2
title_message:
    tax
    lda msg_lo,x
    sta srcptr
    lda msg_hi,x
    sta srcptr+1
    lda msg_row,x
    sta dstptr
    lda msg_page,x
    sta dstptr+1
    ; Bitmap and color addresses advance at different rates.
    lda row_lo,x
    sta map_a
    lda row_hi,x
    sta map_a+1
    lda msg_ink,x
    sta title_ink
    lda msg_width,x
    sta title_width
    ldx #0
-
    txa
    tay
    lda title_ink
    sta (map_a),y
    lda (srcptr),y
    ldy #0
    sty map_b+1
    asl
    asl
    rol map_b+1
    asl
    rol map_b+1
    sta map_b
    lda map_b+1
    ora #$48
    sta map_b+1
    ldy #7
copy_mark:
    lda (map_b),y
    sta (dstptr),y
    dey
    bpl copy_mark
    lda dstptr
    clc
    adc #8
    sta dstptr
    bcc +
    inc dstptr+1
+
    inx
    cpx title_width
    bcc -
    rts
title_last: !byte 0
title_key: !byte 0
title_ink: !byte 0
title_width: !byte 0
title_esc: !byte 0
; Repaint only the middle 16 characters on F3. The Esc hint and
; version stay at opposite ends of this row for every difficulty.
!set line_rows = [19,23,21,21,21,23,21]
!set inset = [0,0,8,8,8,0,0]
msg_width: !for i,0,6 { !byte 32-2*inset[i] }
msg_lo: !for i,0,6 { !byte <(title_lines+i*32+inset[i]) }
msg_hi: !for i,0,6 { !byte >(title_lines+i*32+inset[i]) }
msg_row: !for i,0,6 { !byte <($a000+320*line_rows[i]+32+8*inset[i]) }
msg_page: !for i,0,6 { !byte >($a000+320*line_rows[i]+32+8*inset[i]) }
row_lo: !for i,0,6 { !byte <($8c00+40*line_rows[i]+4+inset[i]) }
row_hi: !for i,0,6 { !byte >($8c00+40*line_rows[i]+4+inset[i]) }
msg_ink: !byte $10,$f0,$d0,$70,$a0,$a0,$c0
title_lines:
    !scr "    return or click to begin    "
    !scr "  f5   load game   /   drive 8  "
    !scr "          f3   casual           "
    !scr "          f3   normal           "
    !scr "         f3   nightmare         "
    !scr " no valid save  /  f5 to retry  "
    !scr "esc menu                   v"
    ; ASCII digits and the period are also C64 screen codes. Leave
    ; the line ending out of the fixed-width bitmap message.
    !binary "VERSION",4
!if * != title_lines+224 { !error "Opening screen text width" }
    ; F5 uses the same reader as the pause menu. The boot ROM vectors
    ; are still intact and no campaign or raster state needs preserving.
read_game:
    lda #$36
    sta $01
    lda #0
    sta $90
    sta $94
    sta $98
    sta $9d
    jsr read_record
    jsr $ffe7
    sei
    lda #$35
    sta $01
    lda #$ff
    sta $dc02
    lda #$fe
    sta $dc00
    lda loaded
    eor #1
    lsr
    rts

validation_image:
!pseudopc engine_init {
    !source "src/engine/validate-save.asm"
    !if * > engine_init+256 { !error "Save checks overflow boot overlay" }
}
    !if engine_init+256 > battle_lead { !error "Save checks overlap battle melody" }
    !if * > engine_reset { !error "Opening code overlaps game startup" }
    ; Native high-resolution artwork. Each cell has eight bitmap bytes
    ; and one screen byte selecting a foreground/background color pair.
    * = $8c00
    !binary "src/art/title.hires",1000,8000
    ; Boot-only settings code uses the gap between colors and bitmap.
    * = $9000
    !source "src/engine/title-options.asm"
    !if * > $9400 { !error "Title settings overlap screen backup" }
    * = $a000
    !binary "src/art/title.hires",8000,0
