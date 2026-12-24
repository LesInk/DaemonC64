; Boot-only reader. Never use the KERNAL LOAD routine on an untrusted
; file. Read a fixed-length record with CHRIN into scratch, then check
; length, sums, version, inventory, stats and bounds before using it.
loaded: !byte 0
read_game:
    lda #$36
    sta $01
    lda #0
    sta $90
    sta $94
    sta $98
    sta $9d
    lda #load_name_end-load_name
    ldx #<load_name
    ldy #>load_name
    jsr $ffbd
    lda #2
    ldx #8
    ldy #2
    jsr $ffba
    jsr $ffc0
    bcs read_error
    ldx #2
    jsr $ffc6
    bcs read_error
    jsr $ffcf
    cmp #0
    bne read_error
    jsr $ffcf
    cmp #>SAVE_BASE
    bne read_error
    lda #0
    sta $fb
    lda #>SAVE_BASE
    sta $fc
-
    jsr $ffb7
    bne read_error
    jsr $ffcf
    ldy #0
    sta ($fb),y
    inc $fb
    bne -
    inc $fc
    lda $fc
    cmp #$68
    bne -
    jsr $ffb7
    cmp #64
    bne read_error
    jsr check_bytes
    lda $fb
    cmp SAVE_CHECK
    bne read_error
    lda $fc
    cmp SAVE_CHECK+1
    bne read_error
    jsr check_save
    bcs read_error
    inc loaded
read_error:
    jsr $ffe7
    sei
    lda #$35
    sta $01
    lda #$ff
    sta $dc02
    lda #$fe
    sta $dc00
    lda loaded
    beq +
    clc
    rts
+
    sec
    rts
load_name: !text "0:CINDER05,P,R"
load_name_end:
check_save:
    lda SAVE_META+11
    cmp #$c5
    beq +
    sec
    rts
+
    lda SAVE_META+12
    cmp #1
    bne invalid_save
    ldx #len(fields)-1
-
    lda SAVE_META+13,x
    cmp save_lower,x
    bcc invalid_save
    cmp save_upper,x
    beq +
    bcs invalid_save
+
    dex
    bpl -
    ldx #26
-
    lda SAVE_META+67,x
    cmp #32
    bcs invalid_save
    lda SAVE_META+40,x
    beq next_slot
    jsr check_type
    bcs invalid_save
    cpx #11
    bcs next_slot
    cmp slot_type,x
    bne invalid_save
next_slot:
    dex
    bpl -
    ldx #10
-
    lda SAVE_META+96,x
    jsr check_type
    bcs invalid_save
    cmp slot_type,x
    bne invalid_save
    dex
    bpl -
    lda SAVE_META+112
    cmp #28
    bcs invalid_save
    ldx #27
-
    lda SAVE_META+113,x
    beq +
    cmp #16
    bcs invalid_save
    lda SAVE_META+141,x
    cmp #127
    bcs invalid_save
    lda SAVE_META+169,x
    cmp #127
    bcs invalid_save
    lda SAVE_META+197,x
    bpl invalid_save
    and #127
    jsr check_type
    bcs invalid_save
    lda SAVE_META+225,x
    cmp #32
    bcs invalid_save
+
    dex
    bpl -
    clc
    rts
invalid_save:
    sec
    rts
check_type:
    cmp #$70
    bcs invalid_save
    and #15
    beq invalid_save
    cmp #11
    rts
save_lower: !byte 1,0,0,0,0,0,0,0,0,0,0,1,0,0,0,4,4,4,4,1,0,0,1
save_upper: !byte 16,2,5,4,255,255,255,255,255,4,4,32,255,255,31,96,96,96,96,255,255,1,16
!if * != save_upper+len(fields) { !error "Update save limits" }

restore_boot:
    lda loaded
    bne +
    rts
+
    dec $01
    ldx #0
-
    lda SAVE_META+112,x
    sta drop_cursor,x
    inx
    cpx #141
    bne -
    ldx #0
-
!for p,0,3 {
    lda SAVE_BASE+256*p,x
    sta history+256*p,x
}
    inx
    bne -
    ldx #10
-
    lda SAVE_META,x
    sta history+1024,x
    lda SAVE_META+96,x
    sta stock,x
    dex
    bpl -
    inc $01
    ldx #26
-
    lda SAVE_META+40,x
    sta pack,x
    lda SAVE_META+67,x
    sta levels,x
    dex
    bpl -
!for i,0,len(fields)-1 {
    lda SAVE_META+13+i
    sta fields[i]
}
    jsr choose_tax
    lda town_ready
    sta restore_seed
    lda #0
    sta town_ready
    lda depth
    sec
    sbc #1
    and #7
    sta room_style
    jsr potion_digits
    jsr scroll_digit
    jsr xp_meter
    jsr prepare_shop
    jsr stamp_depth
    jsr game_select
    ldx #5
-
    txa
    pha
    jsr skill_draw
    pla
    tax
    dex
    bpl -
    rts
