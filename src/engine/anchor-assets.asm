; WALK keeps a single playfield font and uses hardware X/Y scroll.
; The scripted tour retains the earlier four-font benchmark.
* = $4800
!if WALK {
    !binary "build/stress/assets/cavern.bin",512
    !source "src/engine/panel-data.asm"
    * = $4aa0
    !binary "build/stress/assets/cavern.bin",1376,672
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
    !source "src/engine/panel-keys.asm"
panel_keys_end:
    !if * > $ef00 { !error "Panel key overflow" }
    * = $ef00
    !source "src/engine/walk-hud.asm"
    !source "src/engine/options.asm"
    !if * > $f400 { !error "Walk HUD overlaps actor underlays" }
    * = $f8a0
    !source "src/engine/inspect.asm"
    !if * > $fd00 { !error "Inspection overlaps aim" }
    * = $fd00
    !source "src/engine/walk-aim.asm"
    !source "src/engine/gold.asm"
    !if * > $fffa { !error "Aim code overlaps vectors" }
}
!if WALK {
    * = $c000
depth_art: !binary "build/stress/assets/depth-art.bin"
    !if * != $c800 { !error "Expected eight creature pages" }
    !source "src/engine/depths.asm"
    !source "src/engine/tactics.asm"
    !source "src/engine/rooms.asm"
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
    !if * > $57c0 { !error "Belt overflow" }
    ; The last 64 bytes before the generator hold sprite zero. Both
    ; the text and bitmap matrices use the same bank-relative pointer.
    * = $57c0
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
    !if * > $6000 { !error "Generator overlaps camera/map scratch" }
    ; $6000..$67ff is scratch. Only the paused map and camera use it.
    * = $6800
    !source "src/engine/panels.asm"
    !if * > $7000 { !error "Panels overlap character stats" }
} else {
!binary "build/stress/assets/composite-high-fonts.bin",2048,0
!binary "build/stress/assets/composite-high-fonts.bin",2048,4096
!binary "build/stress/assets/composite-high-fonts.bin",2048,8192
}
!if WALK {
    * = $7f00
a_palette: !binary "build/stress/assets/cavern-colors.bin"
    !if * > $7fff { !error "Palette overlaps idle byte" }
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
    !if * != boot_words+242 { !error "Power label length" }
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
combat_end:
    !if * > $d800 { !error "Combat overlaps level plan" }
    * = $d800
map_plan: !fill 2048,0
    !if * > $e000 { !error "Level plan overlaps movement" }
    * = $7400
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
    ; Keep each 64-byte source row in one page, and make indexed
    ; palette lookups take four cycles regardless of the character.
    !if (<PAN_BASE) | (<a_palette) { !error "Pan tables need page alignment" }
}
!if WALK = 0 { !source "src/engine/grid-effects.asm" }
!if DUNGEON {
    !if WALK { !source "src/engine/trade.asm" }
    !if * > $e900 { !error "Dungeon engine overlaps navigation" }
}
!if * > $fffa { !error "Anchor engine overlaps interrupt vectors" }
