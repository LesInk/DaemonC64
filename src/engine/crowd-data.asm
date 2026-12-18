; Extended tier state; no allocations in the legacy binary.
; The benchmark owns zero page while KERNAL is disabled.
crowd_x = $02
crowd_y = $0b
crowd_vx = $14
crowd_vy = $1d
crowd_ticks: !fill 9,0
crowd_moved: !fill 9,0
shot_x = $26
shot_y = $36
shot_dir = $46
shot_ticks: !fill 16,0
shot_input_x = $56
shot_input_y = $66
shot_reason = $76
crowd_clear_a: !fill 16,128
crowd_clear_b: !fill 16,128
crowd_hw_msb: !byte 0
crowd_peak_drawn: !byte 0
crowd_peak_glyphs: !byte 0
crowd_merges: !word 0
crowd_respawns: !word 0
crowd_overflow: !byte 0
cp_font = $86
cp_index = $87
cp_value = $88
cp_x = $89
cp_y = $8a
cp_col = $8b
cp_bit = $8c
cp_next = $8d
cp_count = $8e
cp_cell = $8f
cp_soft_x = $90
cp_glyph = $91
cp_offset = $92
cp_backadd = $93
cp_burst = $94
cp_storm = $95
cp_heading = $96
cp_hits = $97
cp_spawns = $98
prof_stamps: !fill 14,0
crowd_cache_x: !byte 255,255
crowd_cache_y: !byte 255,255
crowd_restore_count: !byte 0,0
crowd_restore_lo: !fill 40,0
crowd_restore_hi: !fill 40,0
crowd_restore_code: !fill 40,0
cp_record_x: !byte 0
crowd_start_x: !byte 104,24,52,80,108,136,164,192,220
crowd_start_y: !byte 64,32,48,64,80,96,112,40,88
crowd_start_dx: !byte 1,1,255,2,254,1,255,2,254
crowd_start_dy: !byte 1,255,1,1,255,2,254,1,255
shot_start_x: !for i,0,15 { !byte 8+(i & 3)*8 }
shot_start_y: !for i,0,15 { !byte 24+(i >> 2)*8 }
shot_dx: !byte 3,3,2,1,0,255,254,253,253,253,254,255,0,1,2,3
shot_dy: !byte 0,1,2,3,3,3,2,1,0,255,254,253,253,253,254,255
crowd_mask_lo: !for i,0,63 { !byte <($6800+i*32) }
crowd_mask_hi: !for i,0,63 { !byte >($6800+i*32) }
cp_pixelrow_lo: !for y,0,143 { !byte <($4400+(2+(y >> 3))*40+4) }
cp_pixelrow_hi: !for y,0,143 { !byte >($4400+(2+(y >> 3))*40+4) }
