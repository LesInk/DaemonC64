; Esc > Save asks for confirmation. Suspend the raster only between
; completed frames. IEC access is synchronous, never part of a play tick.
; $6000-$67ff belongs to the inactive map/pan. Use three pages to
; preserve game RAM across ROM calls and five pages for a bounded record.
save_request: !byte 0
save_prompt: !byte 0
restore_seed: !byte 0
SAVE_BASE = $6300
SAVE_META = $6700
SAVE_CHECK = $67fe
!set fields = [depth,difficulty,walk_power,scrolls,campaign,campaign+1,gold,gold+1,gold+2,potions,potions+1,char_level,xp,xp+1,unspent,permanent,permanent+1,permanent+2,permanent+3,health,mana,town_ready,stock_depth]
; The field list is also used by the boot-only restore code.
disk_pause:
    sei
    lda #0
    sta save_request
    sta $d01a
    sta $d011
    sta $d015
    sta $d418
    ldx #0
    dec $01
-
    lda $00,x
    sta $6000,x
    lda $0200,x
    sta $6100,x
    lda $0300,x
    sta $6200,x
!for p,0,3 {
    lda history+256*p,x
    sta SAVE_BASE+256*p,x
}
    lda #0
    sta SAVE_META,x
    inx
    bne -
    jsr pack_game
    lda restore_seed
    beq +
    sta SAVE_META+34
+
    lda #$36
    sta $01
    ; Restore the KERNAL vectors by copying only from ROM to page 3.
    ; RESTOR ($ff8a) also writes each byte back to $fd30-$fd4f. Those
    ; writes go through ROM into player_aim and jam the next aimed shot.
    ldx #32
-
    lda $fd30-1,x
    sta $0314-1,x
    dex
    bne -
    stx $90
    stx $94
    stx $98
    stx $9d
    jsr check_bytes
    lda $fb
    sta SAVE_CHECK
    lda $fc
    sta SAVE_CHECK+1
    lda #save_name_end-save_name
    ldx #<save_name
    ldy #>save_name
    jsr $ffbd
    lda #1
    ldx #8
    ldy #1
    jsr $ffba
    lda #0
    sta $fb
    lda #>SAVE_BASE
    sta $fc
    lda #$fb
    ldx #0
    ldy #$68
    jsr $ffd8
    bcs disk_error
    ; A successful IEC transfer can still leave a drive-side error.
    lda #0
    jsr $ffbd
    lda #15
    tay
    ldx #8
    jsr $ffba
    jsr $ffc0
    bcs disk_error
    ldx #15
    jsr $ffc6
    bcs disk_error
    jsr $ffcf
    cmp #48
    bne disk_error
    jsr $ffcf
    cmp #48
    bne disk_error
    lda #1
    bne disk_finish
disk_error:
    lda #2
disk_finish:
    pha
    jsr $ffe7
    sei
    lda #$35
    sta $01
    ldx #0
-
    lda $6100,x
    sta $0200,x
    lda $6200,x
    sta $0300,x
    cpx #2
    bcc +
    lda $6000,x
    sta $00,x
+
    inx
    bne -
    pla
    sta disk_result
    jsr save_status
    lda $dd00
    and #$fc
    ora #2
    sta $dd00
    lda #0
    sta split_stage
    sta $dc03
    lda #36
    sta $d012
    sta irq_lines
    lda #1
    sta $d019
    sta $d01a
    cli
    rts
save_name: !text "@0:CINDER05"
save_name_end:
disk_result: !byte 0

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
