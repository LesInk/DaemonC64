; These routines move into the retired engine_init code at startup.
; They must survive floor generation and run with the KERNAL mapped in.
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
    ldx #SAVE_FIELDS-1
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
!if * != save_upper+SAVE_FIELDS { !error "Update save limits" }

; Two running sums cover the entire record except their stored values.
; Reading a file never executes the two address bytes in its PRG header.
check_bytes:
    lda #0
    sta $fb
    sta $fc
    sta $fd
    lda #>SAVE_BASE
    sta $fe
    ldy #0
-
    lda ($fd),y
    clc
    adc $fb
    sta $fb
    clc
    adc $fc
    sta $fc
    iny
    bne +
    inc $fe
+
    cpy #254
    bne -
    lda $fe
    cmp #$67
    bne -
    rts
