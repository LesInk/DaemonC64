; Exactly two Explosive elites can exist on an ordinary floor.
; The corpses' coordinates remain in their slots after unlinking.
; Two independent counters survive a portal visit but expire on death.
blast_fuse: !byte 0,0
blast_alert: !byte 0
clear_blasts:
    sta blast_fuse
    sta blast_fuse+1
    sta blast_alert
    rts
arm_explosion:
    jsr elite_trait
    cmp #EXPLOSIVE_ELITE
    bne blast_done
    ldy #0
    txa
    bpl +
    iny
+
    lda #HALF_SECOND+8
    sta blast_fuse,y
blast_done:
    rts
check_blasts:
    lda blast_fuse
    ora blast_fuse+1
    beq blast_done
    lda #0
    sta blast_alert
    lda elite_slot
    ora #EXPLOSIVE_ELITE
    tax
    ldy #0
    jsr fuse_step
    lda elite_slot
    ora #EXPLOSIVE_ELITE+128
    tax
    ldy #1
fuse_step:
    lda blast_fuse,y
    beq blast_done
    sec
    sbc #1
    sta blast_fuse,y
    cmp #8
    bcc detonate
    ; Warn nearby knights only. Monsters outside the camera still
    ; finish their attack and use normal walls and floor collision.
    lda a_x,x
    sec
    sbc a_x
    jsr magnitude
    cmp #9
    bcs blast_done
    lda a_y,x
    sec
    sbc a_y
    jsr magnitude
    cmp #9
    bcs blast_done
    inc blast_alert
    rts
detonate:
    ; Emit a short fire ray per tick. Values 8..1 deliberately use
    ; fixed vectors, including 8 (east), independent of previous aim.
    adc #1
    sta spread
    lda #0
    sta aim_octant
    stx shooter
    lda #8
    sta cast_type
    lda spread
    cmp #8
    bne +
    jsr whoosh
+
    jmp shot_spawn
