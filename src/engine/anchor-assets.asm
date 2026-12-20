; Four 2-pixel vertical phases, sprite images, and a permanent text header
; all fit in bank 1. No gameplay RAM needs to be banked out during a pan.
* = $4800
!binary "build/stress/assets/composite-low-fonts.bin",2048
* = $5000
!binary "build/stress/assets/effects.bin"
* = $5200
!source "build/stress/assets/anchor-data.asm"
a_turns: !fill 101,0
a_turns_hi: !fill 101,0
!if * > $5800 { !error "Actor records overflow" }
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
; $c000..$c7ff frozen strip, $c800..$cbff actor underlays
* = $cc00
!binary "build/stress/assets/anchor-pairs.bin"
* = $e000
!source "src/engine/anchor-movement.asm"
!source "src/engine/anchor-camera.asm"
!source "src/engine/grid-effects.asm"
!if * > $fffa { !error "Anchor engine overlaps interrupt vectors" }
