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
    jsr title_mouse_init
    lda #$3b
    sta $d011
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
    jsr title_pointer
title_poll:
    lda #$ff
    sta $dc02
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
    jsr title_paddles        ; leave port 1 selected between scans
    txa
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
    jsr title_mouse_release
    ; A held start click must not also buy something at the counter.
    lda #16
    sta mouse_down
    lda #0
    sta $d015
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
    !scr "f5 load game    alt+m mouse grab"
    !scr "          f3   casual           "
    !scr "          f3   normal           "
    !scr "         f3   nightmare         "
    !scr "no save / f5    alt+m mouse grab"
    !scr "esc menu                   v"
    ; ASCII digits and the period are also C64 screen codes. Leave
    ; the line ending out of the fixed-width bitmap message.
    !binary "VERSION",4
!if * != title_lines+224 { !error "Opening screen text width" }
    ; F5 uses the same reader as the pause menu. The boot ROM vectors
    ; are still intact and no campaign or raster state needs preserving.
read_game:
    jsr title_mouse_release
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
    jsr title_paddles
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
    ; The 1351 sample bytes double as the KERNAL clock during startup.
    ; Preserve them for F5 and for the original serial workspace backup.
title_clock: !word 0
title_mouse_init:
    lda mouse_pot
    sta title_clock
    lda mouse_pot+1
    sta title_clock+1
    ; The bitmap ends at $bf3f. Two free sprite slots immediately above
    ; it hold the in-game crosshair and a black outline for bright flames.
    ldx #63
-
    lda cursor_sprite,x
    sta $bf40,x
    dex
    bpl -
    lda #$fd
    sta $8ff8
    lda #$fe
    sta $8ff9
    lda #1
    sta $d027
    lda #0
    sta $d028
title_paddles:
    lda #$40
    sta $dc00
    lda #$c0
    sta $dc02
    rts
title_mouse_release:
    lda title_clock
    sta mouse_pot
    lda title_clock+1
    sta mouse_pot+1
    lda #0
    sta mouse_ready          ; discard the first delta after ROM or bank changes
    rts
title_pointer:
    jsr mouse_read
    jsr mouse_publish
    ; Sprite 1 sits behind sprite 0, one pixel up and left. Subtract
    ; across the full nine-bit X coordinate at the 255/256 boundary.
    lda $d000
    sec
    sbc #1
    sta $d002
    lda mouse_msb
    sbc #0
    asl
    ora mouse_msb
    sta $d010
    lda $d001
    sec
    sbc #1
    sta $d003
    lda #3
    sta $d015
    rts
    !if * > $9400 { !error "Title settings overlap screen backup" }
    * = $a000
    !binary "src/art/title.hires",8000,0
    * = $bf80
    !for r,0,16 {
        !if (r >= 7) & (r <= 9) {
            !byte $ff,$7f,$80
        } else {
            !byte $01,$c0,$00
        }
    }
    !fill 13,0
