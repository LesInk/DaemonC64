; Reset-only HUD decompression. Tokens: 0=end; 1..127=literal byte count;
; 128..255=length (low 7 bits)+3 followed by a little-endian back distance.
; Overlapping matches are intentional (e.g. a long run of zero bitmap bytes).
; srcptr is the stream, dstptr the output, map_a the back-reference source.
c_restore_compressed_hud:
    lda #<$6000
    sta srcptr
    lda #>$6000
    sta srcptr+1
    lda #<$7900
    sta dstptr
    lda #>$7900
    sta dstptr+1
c_hud_token:
    jsr c_hud_get_byte
    beq c_hud_finished
    bmi c_hud_match
    tax
c_hud_literal:
    jsr c_hud_get_byte
    jsr c_hud_emit
    dex
    bne c_hud_literal
    beq c_hud_token
c_hud_match:
    and #127
    clc
    adc #3
    tax
    jsr c_hud_get_byte
    sta c_hud_distance
    jsr c_hud_get_byte
    sta c_hud_distance+1
    sec
    lda dstptr
    sbc c_hud_distance
    sta map_a
    lda dstptr+1
    sbc c_hud_distance+1
    sta map_a+1
c_hud_match_byte:
    ldy #0
    lda (map_a),y
    jsr c_hud_emit
    inc map_a
    bne +
    inc map_a+1
+
    dex
    bne c_hud_match_byte
    beq c_hud_token
c_hud_finished:
    rts
c_hud_get_byte:
    ldy #0
    lda (srcptr),y
    inc srcptr
    bne +
    inc srcptr+1
+
    ora #0
    rts
c_hud_emit:
    sta (dstptr),y
    inc dstptr
    bne +
    inc dstptr+1
+
    rts
c_hud_distance: !word 0
c_map_static: !byte 0
