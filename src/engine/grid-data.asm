; World positions are 8x8 character cells. Sparse ground items are separate.
g_x = $02
g_y = $22
g_dir = $42
g_fx_x = $62
g_fx_y = $82
g_fx_dir = $a2
g_tx = $c2
g_ty = $c3
g_bit = $c4
g_index = $c5
g_oldx = $c6
g_oldy = $c7
g_wantx = $c8
g_wanty = $c9
g_tmp = $ca
g_localx = $cb
g_localy = $cc
g_glyph = $cd
g_phase = $ce
g_loop = $cf
g_fx_nx = $d0
g_fx_ny = $d1
!ifndef DUNGEON { DUNGEON = 0 }
!if DUNGEON = 0 {
g_steps: !fill CREATURE_COUNT+1,0
g_item_x: !fill ITEM_COUNT,0
g_item_y: !fill ITEM_COUNT,0
g_item_kind: !fill ITEM_COUNT,0
g_item_qty: !fill ITEM_COUNT,0
g_zero_start:
g_inventory_lo: !fill 4,0
g_inventory_hi: !fill 4,0
g_turn: !word 0
g_moves: !word 0
g_blocked: !word 0
g_pickups: !word 0
g_drops: !word 0
g_covered: !word 0
g_recovered: !word 0
g_exposed: !word 0
g_was_covered: !byte 0
g_zero_end:
}
g_fx_ticks: !fill EFFECT_COUNT,0
g_fx_age: !fill EFFECT_COUNT,0
g_fx_seen_lo: !fill EFFECT_COUNT,0
g_fx_seen_hi: !fill EFFECT_COUNT,0
g_fx_cursor: !byte 0
g_fx_maxgap: !byte 0
g_stamps: !fill 14,0
g_job: !byte 255
g_build_index: !byte 0
g_build_turn: !word 0
g_front_turn: !word 0
g_build_cx: !byte 8
g_build_cy: !byte 16
g_front_cx: !byte 8
g_front_cy: !byte 16
g_saved_cx: !byte 0
g_saved_cy: !byte 0
g_row_end: !byte 0
g_batch: !byte 0
g_job_overrun: !byte 0
g_probe_mask: !byte 0
g_fx_ids: !fill 8,255
grid_fx_pointer: !fill 8,$40
grid_fx_msb: !byte 0
grid_fx_enable:
!if EFFECT_COUNT < 8 { !byte (1 << EFFECT_COUNT)-1 } else { !byte 255 }
g_dx: !byte 1,1,0,255,255,255,0,1
g_dy: !byte 0,1,1,1,0,255,255,255
g_efdx: !byte 3,2,0,254,253,254,0,2
g_efdy: !byte 0,2,3,2,0,254,253,254
g_player_x: !byte 12,13,14,14,14,13,12,12
g_player_y: !byte 23,23,23,24,23,23,23,22
g_walker_x: !byte 14,14,13,13
g_walker_y: !byte 24,25,25,24
g_occ_lo: !for y,0,127 { !byte (y & 15)*16 }
g_occ_hi: !for y,0,127 { !byte $68+(y >> 4) }
g_fx_start_x: !for i,0,EFFECT_COUNT-1 { !byte 16+((i*13) % 216) }
g_fx_start_y: !for i,0,EFFECT_COUNT-1 { !byte 24+((i*7) % 88) }

!if SIZED {
!if COMPOSITE & (DUNGEON = 0) {
g_actor_color: !fill CREATURE_COUNT+1,1
g_item_color: !fill ITEM_COUNT,7
}
g_build_step: !word 0
g_front_step: !word 0
s_phase_back: !byte 0
s_phase_front: !byte 0
s_peak_step: !byte 0
s_peak_stamps: !fill 10,0
s_actor: !byte 0
s_size: !byte 0
s_row: !byte 0
s_col: !byte 0
s_base_x: !byte 0
s_base_y: !byte 0
s_new_x: !byte 0
s_new_y: !byte 0
s_code: !byte 0
s_clear: !byte 0
s_old_cx: !byte 8
s_old_cy: !byte 16
s_saved_kind: !byte 0
!if DUNGEON = 0 {
g_size: !fill CREATURE_COUNT+1,1
s_schedule:
!if COMPOSITE { !byte 3,5,13,29 } else { !byte 3,5,7,13,15,21,23,29,31 }
s_start_x: !byte 12,13,20,24,28,20,24,28,20,24,28,20
s_start_y: !byte 22,24,20,20,20,24,24,24,28,28,28,36
}
}
