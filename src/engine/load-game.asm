; Open the read-only channel selected in save-game.asm.
read_open:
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
    lda loaded
    clc
    adc #2                    ; 2 = failure, 3 = valid record
    rts
