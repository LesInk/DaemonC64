; On-machine generator. Each call does a bounded part of the work so SID,
; input and the split IRQ remain live. Temporary values live in the pan
; scratch area. Generation never overlaps a camera move or the atlas.
axis: !byte 6,16,26,36,48,60,70,80,90,100,112,122
random:
    ; Galois LFSR. Fold the high byte into the result so consecutive
    ; choices do not simply shift the preceding doorway one position.
    lsr seed+1
    ror seed
    bcc +
    lda seed+1
    eor #$b4
    sta seed+1
+
    lda seed
    eor seed+1
    rts
begin_floor:
    ; Hold the middle split in its existing black interval until all
    ; 18 new rows and their colors have been published. The IRQ still
    ; switches back to the bitmap HUD. No extra work on the raster.
    lda #0
    sta s_phase_back
    lda walk_blank
    sta walk_y
    lda step_count
    eor $dc04
    sta seed
    lda step_count+1
    eor $dd04
    ora #1
    sta seed+1
    jsr floor_setup
    lda #1
    sta generating
    lda #0
    sta gen_n
    sta clear_slot
    sta progress_clock
    sta progress_column
    sta gen_row
    sta gen_col
    sta grid_fx_enable
    sta panel
    sta repaint
    ldx #39
-
    lda wait_title,x
    sta $4400,x
    dex
    bpl -
    rts
clear_slot: !byte 0
wait_title: !scr "generating ... "
    !fill 25,32

progress_clock: !byte 0
progress_column: !byte 0
generate_tick:
    lda generating
    cmp #7
    bne +
    dec $01
    jsr recall_view
    inc $01
    rts
+
    cmp #6
    bne +
    jmp heal_slice
+
    ; Keep progress after the label and inside the 40-column header.
    inc progress_clock
    lda progress_clock
    and #15
    bne +
    ldx progress_column
    cpx #25
    bcs +
    lda #35
    sta $440f,x                 ; progress fits the single header row
    inc progress_column
+
    lda generating
    cmp #1
    beq gen_clear
    cmp #2
    bne +
    jmp gen_rooms
+
    cmp #3
    bne +
    jmp build_plan_row
+
    cmp #5
    bne +
    jmp enter_floor
+
    jmp populate
gen_clear:
    ; Clear the previous run in 32-ID batches alongside the empty map.
    lda gen_n
    cmp #24
    bcs clear_world
    ldx clear_slot
    ldy #32
    lda #0
-
    cpx #128
    bcs +
    sta burn_x,x
+
    sta row_heads,x
    sta actor_next,x
    sta enemy_hp,x
    sta enemy_phase,x
    sta enemy_flash,x
!for page,0,3 { sta A_SAVED+page*256,x }
    cpx #160
    bcs +
    sta $f800,x
+
    inx
    dey
    bne -
    stx clear_slot
clear_world:
    lda gen_n
    clc
    adc #$80
    ; The generator owns the world while the playfield is blank.
    ; Patch one page per pass and save a cycle on each of 16,384 cells.
    sta clear_page+2
    ldy #0
    ldx #3
    lda #1
clear_page:
    sta $8000,y
    iny
    bne clear_page
    inc clear_page+2
    inc gen_n
    lda gen_n
    cmp #64
    bne +
    jsr clear_discovery
    lda town_ready
    bne gen_stage
    lda seed
    sta campaign
    lda seed+1
    sta campaign+1
    jmp gen_stage
+
    lda #1
    dex
    bne clear_page
    rts
gen_stage:
    inc generating
    lda #0
    sta gen_n
    sta gen_col
    sta gen_row
    rts
gen_rooms:
    ; Spread the three graphics uploads over separate generation ticks.
    lda gen_n
    cmp #6
    bcs +
    jsr species
+
    lda depth
    cmp #DEPTH_COUNT
    bne +
    jmp carve_arena
+
    lda #2
    sta gen_batch
gen_room:
    ldx gen_col
    lda axis,x
    sta cx
    sec
    sbc #4
    sta gx
    ldy gen_row
    lda axis,y
    sta cy
    sec
    sbc #4
    sta gy
    lda #8
    sta gw
    sta gh
    jsr carve
    jsr cut_room
    ; Every site connects west or north to a previously carved site.
    ; Additional links form loops. Width eight joins two chambers.
    jsr random
    sta gen_roll
    ldx gen_col
    beq try_north
    lda gen_row
    beq open_west
    ldy room_style
    lda gen_roll
    and link_mask,y
    beq try_north
open_west:
    lda axis-1,x
    clc
    adc #4
    sta gx
    lda cx
    sec
    sbc gx
    sbc #4
    sta gw
    jsr door_span
    sta gh
    lsr
    sta g_tmp
    lda cy
    sec
    sbc g_tmp
    sta gy
    jsr carve
try_north:
    ldx gen_row
    beq next_site
    lda gen_col
    beq open_north
    ldy room_style
    lda gen_roll
    and link_mask,y
    cmp #1
    beq next_site
open_north:
    lda axis-1,x
    clc
    adc #4
    sta gy
    lda cy
    sec
    sbc gy
    sbc #4
    sta gh
    jsr door_span
    sta gw
    lsr
    sta g_tmp
    lda cx
    sec
    sbc g_tmp
    sta gx
    jsr carve
next_site:
    jsr next_center
    bcs gen_stage_jump
    dec gen_batch
    beq +
    jmp gen_room
+
    rts
gen_stage_jump:
    jmp gen_stage
door_span:
    jsr random
    and #7
    sta g_tmp
    lda room_style
    asl
    asl
    asl
    ora g_tmp
    tax
    lda doors,x
    rts
next_center:
    inc gen_n
    inc gen_col
    lda gen_col
    cmp #12
    bcc +
    lda #0
    sta gen_col
    inc gen_row
+
    lda gen_row
    cmp #12
    rts
carve:
    ldx gy
-
    lda cache_lo,x
    clc
    adc gx
    sta dstptr
    lda cache_hi,x
    sta dstptr+1
    ldy gw
    lda #0
carve_cell:
    dey
    sta (dstptr),y

    bne carve_cell
    inx
    dec gh
    bne -
    rts

; Translate the rock mask once. A toe with solid backing is passable.
; Sample the collision boundary for the compact HUD map.
build_plan_row:
    ldx gen_n
    lda cache_lo,x
    sta srcptr
    lda cache_hi,x
    sta srcptr+1
    lda cache_lo+1,x
    sta dstptr
    lda cache_hi+1,x
    sta dstptr+1
    lda cache_lo-1,x
    sta map_a
    lda cache_hi-1,x
    sta map_a+1
    ldy #0
plan_cell:
    lda (srcptr),y
    beq plan_floor
    cpx #0
    beq plan_wall
    cpx #127
    beq plan_wall
    lda (dstptr),y
    bne plan_wall
    lda (map_a),y
    beq plan_wall
    lda #30
    sta (srcptr),y
    bne plan_floor
plan_wall:
    tya
    eor gen_n
    and #3
    bne +
    lda #31
    sta (srcptr),y
+
    sec
    bcs plan_bit
plan_floor:
    clc
plan_bit:
    rol gen_bits
    iny
    tya
    and #7
    bne plan_cell
    sty gen_tile
    txa
    and #3
    cmp #2
    bne plan_continue
    ; Two minimap samples per source byte.
    txa
    and #$7c
    sta g_tmp
    lda gen_tile
    sec
    sbc #1
    lsr
    lsr
    lsr
    lsr
    lsr
    ora g_tmp
    tay
    lda gen_bits
    asl
    asl
    asl
    lda map_terrain,y
    rol
    sta map_terrain,y
    lda gen_bits
    lsr
    lsr
    lda map_terrain,y
    rol
    sta map_terrain,y
plan_continue:
    ldy gen_tile
    cpy #128
    bcs +
    jmp plan_cell
+
    inc gen_n
    bpl +
    jmp gen_stage
+
    rts

; Populate disjoint patches of the open 8x8 core. Actor IDs and sizes
; remain stable across a run. The first room is a known landing zone.
spawn_hp: !byte 20,4,10,24
loot_cycle: !byte 17,18,17,22,17,18,17,27
populate:
    lda depth
    cmp #DEPTH_COUNT
    bne +
    jmp populate_arena
+
    lda #3
    sta gen_batch
pop_site:
    ldx gen_col
    lda axis,x
    sta cx
    ldx gen_row
    lda axis,x
    sta cy
    ldx gen_n
    beq pop_extra
    cpx #2
    beq pop_extra
    lda cx
    sec
    sbc #3
    sta gx
    lda cy
    sec
    sbc #3
    sta gy
    jsr spawn_actor
pop_extra:
    lda gen_n
    cmp #112
    bcs pop_loot
    clc
    adc #144
    tax
    lda cx
    clc
    adc #1
    sta gx
    lda cy
    clc
    adc #1
    sta gy
    jsr spawn_actor
pop_loot:
    lda gen_n
    beq pop_next
    lda cx
    sec
    sbc #3
    sta gx
    lda cy
    clc
    adc #1
    sta gy
    jsr random
    and #7
    tax
    jsr floor_loot
    pha
    lda gen_n
    dec $01
    jsr supply_bit
    tax
    inc $01
    pla
    cpx #0
    bne pop_next
    jsr place_item
pop_next:
    jsr next_center
    bcs pop_done
    dec gen_batch
    bne pop_site
    rts
pop_done:
    lda #3
    sta gx
    lda #4
    sta gy
    ldx #2
    jsr spawn_actor
    ldy #68
    dec $01
    lda (record_ptr),y
    inc $01
    tax
    and #16
    bne +
    lda #17
    jsr entrance_coin
+
    txa
    and #8
    bne +
    lda #17
    sta $8204
+
    txa
    and #2
    bne +
    lda #22
    sta $8186
+
    txa
    and #1
    bne +
    lda #27
    sta $8207
+
    ; Arrive beside the corresponding stair, never on it.
    lda #5
    ldy #5
    ldx ascending
    beq +
    lda #123
    ldy #122
+
    sta gx
    sty gy
    ldx #0
    jsr spawn_actor
mark_stairs:
    jsr stamp_stairs
    inc generating
    lda depth
    cmp #16
    beq +
    dec $01
    lda #32
    sta recall_byte
    lda #28
    sta log_index
    lda #0
    sta recall_bit
    inc $01
    lda #7
    sta generating
+
    rts

spawn_actor:
    cpx #0
    beq +
    lda depth
    cmp #16
    beq +
    stx gen_id
    dec $01
    jsr history_actor
    tay
    inc $01
    ldx gen_id
    cpy #0
    beq +
    jmp random
+
    lda gx
    sta a_x,x
    lda gy
    sta a_y,x
    cpx #0
    beq +
    tay
    lda row_heads,y
    sta actor_next,x
    txa
    sta row_heads,y
+
    jsr random
    and #3
    sta a_dir,x
    ldy a_size,x
    jsr spawn_health
    sta enemy_hp,x
    cpx #0
    bne +
    ldy #0
+
    tya
    asl
    asl
    asl
    sta g_tmp
    tya
    clc
    adc g_tmp
    sta gen_id
    lda a_size,x
    sta gw
    sta gh
    ldx gy
spawn_row:
    lda cache_lo,x
    clc
    adc gx
    sta dstptr
    lda cache_hi,x
    sta dstptr+1
    stx gen_tile
    ldx gen_id
    ldy #0
-
    lda a_art,x
    sta (dstptr),y
    inx
    iny
    cpy gw
    bcc -
    stx gen_id
    ldx gen_tile
    inx
    dec gh
    bne spawn_row
    rts
generator_end:
