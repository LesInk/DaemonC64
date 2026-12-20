; Four 2-pixel vertical phases, sprite images, and a permanent text header
; all fit in bank 1. No gameplay RAM needs to be banked out during a pan.
* = $4800
!binary "build/stress/assets/composite-low-fonts.bin",2048
* = $5000
!binary "build/stress/assets/effects.bin"
* = $5200
!source "build/stress/assets/anchor-data.asm"
!if DUNGEON {
; Generated actor planes start at $5200, navigation data at $e900.
    !if * > $f400 { !error "Dungeon navigation tables overflow" }
!if WALK {
    !if * > $ef00 { !error "Walk tables overlap HUD routine" }
    * = $ef00
    !source "src/engine/walk-hud.asm"
    !if * > $f400 { !error "Walk HUD overlaps actor underlays" }
    * = $fd00
    !source "src/engine/walk-aim.asm"
    !if * > $fffa { !error "Aim code overlaps vectors" }
}
    * = $c800
a_turns: !fill 256,0
a_turns_hi: !fill 256,0
} else {
a_turns: !fill 101,0
a_turns_hi: !fill 101,0
!if * > $5800 { !error "Actor records overflow" }
}
!if WALK {
    ; The last 64 bytes before the scroll fonts hold sprite zero. Both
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
!binary "build/stress/assets/composite-high-fonts.bin",2048,0
!binary "build/stress/assets/composite-high-fonts.bin",2048,4096
!binary "build/stress/assets/composite-high-fonts.bin",2048,8192
* = $7700
a_palette: !binary "build/stress/assets/anchor-colors.bin"
* = $7900
!binary "build/stress/assets/anchor-hud.bin"
* = $8000
!binary "build/stress/assets/anchor-world.bin"
; Both profiles freeze rows at $c000..$c7ff. The small tour stores actor
; underlays at $c800. The dungeon stores 16-bit turn counters there and
; places nine full 256-byte underlay planes at $f400..$fcff.
* = $cc00
!binary "build/stress/assets/anchor-pairs.bin"
* = $e000
!source "src/engine/anchor-movement.asm"
!source "src/engine/anchor-camera.asm"
!if WALK = 0 { !source "src/engine/grid-effects.asm" }
!if DUNGEON {
    !if * > $e900 { !error "Dungeon engine overlaps navigation" }
}
!if * > $fffa { !error "Anchor engine overlaps interrupt vectors" }
