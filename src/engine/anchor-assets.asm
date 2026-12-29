; WALK keeps a single playfield font and uses hardware X/Y scroll.
; The scripted tour retains the earlier four-font benchmark.
* = $4800
!if WALK {
    !binary "build/stress/assets/cavern.bin",512
    !source "src/engine/panel-data.asm"
    * = $4aa0
    !binary "build/stress/assets/cavern.bin",544,672
    ; Font cells 152..167 alias sprites 51 and 52. Keep clear of
    ; the two extra pan rows ending at $4cbc.
    !if * != $4cc0 { !error "Spell sprite alignment" }
    !set spell_pixels = [0,8,40,30,62,119,99,54,28,0,0,8,8,73,42,28,247,28,42,73,8,8]
    !for s,0,1 {
        !fill 15,0
        !for j,0,10 { !byte 0,spell_pixels[11*s+j],0 }
        !fill 16,0
    }
    !binary "build/stress/assets/cavern.bin",704,1344
} else {
    !binary "build/stress/assets/composite-low-fonts.bin",2048
}
* = $5000
!binary "build/stress/assets/effects.bin"
* = $5200
!source "build/stress/assets/anchor-data.asm"
!if DUNGEON {
; Generated actor planes start at $5200, navigation data at $e900.
    !if * > $f400 { !error "Dungeon navigation tables overflow" }
!if WALK {
    !if * > $ef00 { !error "Walk tables overlap HUD routine" }
    !if terrain_class != a_tint+128 { !error "Tile flags must occupy the unused left gear inks" }
    !source "src/engine/view.asm"
    !source "src/engine/atlas.asm"
    !source "src/engine/panel-keys.asm"
    !source "src/engine/save-menu.asm"
    !source "src/engine/challenge.asm"
    !source "src/engine/compare.asm"
    !source "src/engine/trophy.asm"
    ; The second part of the drum envelope fits before the HUD code.
    ; Drop the pitch after the attack. This also darkens the tail of
    ; the snare while the shorter hats are already dying away.
drum_tail:
    lda song
    cmp #BATTLE_SONG
    bne +
    lda music_clock
    cmp #3
    bne +
    lda #6
    sta $d408
+
    jmp audio_events
    !source "src/engine/gold.asm"
panel_keys_end:
    !if * > $ef00 { !error "Panel key overflow" }
    * = $ef00
hud_start:
    !source "src/engine/walk-hud.asm"
    !source "src/engine/options.asm"
    !if * > $f400 { !error "Walk HUD overlaps actor underlays" }
    ; The last initialized bytes now belong to the options menu.
    ; Generation clears four full underlay planes and five compact
    ; 32-byte planes. Leave all bytes after them free until the vectors.
underlays_end = A_SAVED + 4*256 + 5*32
vectors_start = $fffa
    !if underlays_end > vectors_start { !error "Underlays overlap vectors" }
}
!if WALK {
    * = $c000
depth_art: !binary "build/stress/assets/depth-art.bin"
    !if * != $c800 { !error "Expected eight creature pages" }
    !source "src/engine/depths.asm"
    !source "src/engine/tactics.asm"
    !source "src/engine/rooms.asm"
    ; Track changes fit in the spare space below the enemy state pages.
    !source "src/engine/instruments.asm"
depth_end:
    !if * > $cd00 { !error "Depth logic overlaps enemy planes" }
    * = $cd00
enemy_phase: !fill 256,0
enemy_flash: !fill 256,0
} else {
    * = $c800
a_turns: !fill 256,0
a_turns_hi: !fill 256,0
}
} else {
a_turns: !fill 101,0
a_turns_hi: !fill 101,0
!if * > $5800 { !error "Actor records overflow" }
}
!if WALK {
    * = $5700
held_sprite: !fill 64,0
    !source "src/engine/belt.asm"
    ; Stage a complete panel row in the slack between cursor sprites.
    ; No indexed read can cross a page during the publish loop.
row_chars: !fill 33,0
row_inks: !fill 33,0
serial_backup: !fill zp_size_90,0
    !if * > $57c0 { !error "Belt overflow" }
    ; The last 64 bytes before the generator hold sprite zero. Both
    ; the text and bitmap matrices use the same bank-relative pointer.
    * = $57c0
cursor_sprite:
    !for r,0,14 {
        !if r = 7 {
            !byte $fc,$7e,0
        } else {
            !if (r = 6) | (r = 8) { !byte 0,0,0 } else { !byte 1,0,0 }
        }
    }
    !fill 19,0
}
* = $5800
!if WALK {
    !source "src/engine/generate.asm"
    !source "src/engine/treasure.asm"
    !source "src/engine/hover.asm"
    ; Both solo pitch arrays use the seven town pitches first. This
    ; keeps the original recording intact and reuses matching notes.
solo_lo:
    !binary "src/art/town.siddata",7,32+14*PAL
    !binary "src/art/finale.siddata",15,167+30*PAL
hover_end:
    !if * > $6000 { !error "Generator overlaps camera/map scratch" }
    ; $6000..$67ff is scratch. Only the paused map and camera use it.
    * = $6800
    !source "src/engine/panels.asm"
solo_hi:
    !binary "src/art/town.siddata",7,39+14*PAL
    !binary "src/art/finale.siddata",15,182+30*PAL
    ; The first 71 bytes of the asset are the lead at battle_lead.
    ; Each drum byte holds four events in time order, low bits first.
battle_hits: !binary "src/art/finale.siddata",64,71
win_steps:   !binary "src/art/finale.siddata",32,135
    ; Short square kick, noise snare and brighter noise hi-hat.
    ; Keep sustain at zero so each hit decays even over an empty step.
drum_pitch: !byte $0a,$16,$40
drum_ad:    !byte $04,$04,$02
drum_wave:  !byte $41,$81,$81
panels_end:
    !if * > $7000 { !error "Panels overlap character stats" }
} else {
!binary "build/stress/assets/composite-high-fonts.bin",2048,0
!binary "build/stress/assets/composite-high-fonts.bin",2048,4096
!binary "build/stress/assets/composite-high-fonts.bin",2048,8192
}
!if WALK {
    ; The former pan palette holds row pointers and two rows of colors.
    * = $7f00
    !source "src/engine/pan-rows.asm"
    !if * > $7fff { !error "Pan pointers overlap idle byte" }
} else {
    * = $7700
a_palette: !binary "build/stress/assets/anchor-colors.bin"
}
* = HUD_BITMAP
!binary "build/stress/assets/anchor-hud.bin"
* = $8000
!if WALK {
    ; Boot-only data is consumed before the generator fills this region.
boot_inks: !binary "build/stress/assets/ground-inks.bin"
    ; Copied to unused RAM below BASIC before the first floor is built.
power_words = $0700
boot_words:
    !scr "ward 5s every 10s     "
    !scr "leech +1 hp per swing "
    !scr "pierce +3 bow damage  "
    !scr "siphon +1 mp per hit  "
    !scr "focus +1 mp per pulse "
    !scr "stone -1 physical     "
    !scr "frost -2 fire damage  "
    !scr "haste 2x regen -0t    "
    !scr "grace +6 immune ticks "
    !scr "brew full heal potion "
    !scr "stride 2x walk speed  "
    !scr "block ready 8s"
    !if * != boot_words+256 { !error "Power label length" }
    !source "src/engine/opening.asm"
    !fill $c000-*,1
world_end:
    !if * != $c000 { !error "Unexpected world size" }
} else {
    !binary "build/stress/assets/anchor-world.bin"
}
; The earlier tours use a separate strip at $c000 and a pair table.
; WALK puts the bestiary and travel routines here instead.
!if WALK = 0 {
    * = $cc00
    !binary "build/stress/assets/anchor-pairs.bin"
} else {
    ; Only game logic runs under the I/O window. The IRQ saves the bank.
    * = $d000
    !source "src/engine/combat.asm"
    !source "src/engine/melee.asm"
    !source "src/engine/history.asm"
    !source "src/engine/pack-game.asm"
    !source "src/engine/utilities.asm"
    !source "src/engine/ground-log.asm"
combat_end:
    !if * > $e000 { !error "Combat overlaps movement" }
    * = $7400
music_start:
    !source "src/engine/music.asm"
music_end:
    !if * > HUD_BITMAP { !error "SID overlaps bitmap" }
    * = $7e00
map_terrain: !fill 128,0
map_known: !fill 128,0
    * = $4740
    ; HUD sprite 6 is a diamond. Sprite 7 frames the current viewport.
    !byte $20,0,0,$70,0,0,$f8,0,0,$70,0,0,$20,0,0
    !fill 49,0
    !byte $ff,$80,0
    !for j,0,3 { !byte $80,$80,0 }
    !byte $ff,$80,0
    !fill 46,0
}
* = $e000
!source "src/engine/anchor-movement.asm"
!source "src/engine/anchor-camera.asm"
!if WALK {
    !if <PAN_BASE { !error "Pan tables need page alignment" }
}
!if WALK = 0 { !source "src/engine/grid-effects.asm" }
!if DUNGEON {
    !if WALK {
        !source "src/engine/trade.asm"
town_steps: !binary "src/art/town.siddata",32
    ; The inventory and trade screens index the same words as inspect.
    ; Keep every 8-byte word intact, including the ten equipment types.
name_words:
    !scr "common  ","uncommon","epic    ","rare    ","legendar","mythic  ","unique  "
    !scr "sword   ","crossbow","ring    ","amulet  ","armor   ","shield  "
    !scr "helmet  ","leggings","belt    ","shoes   "
    !scr "mighty  ","wise    ","swift   ","stout   "
    !scr "deftly  ","boldly  ","hotly   ","wildly  "
    !scr "of/wit  ","of/aim  ","of/life ","of/fire "
    !scr "maji's  "
    !if * != name_words+30*8 { !error "Equipment name width" }
trade_end:
    }
    !if * > $e900 { !error "Dungeon engine overlaps navigation" }
}
!if * > $fffa { !error "Anchor engine overlaps interrupt vectors" }
