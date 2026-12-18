* = $5000
!if GRID {
    !binary "build/stress/assets/effects.bin"
    * = $5200
grid_art: !binary "build/stress/assets/grid-chars.bin"
    * = $7000
    !source "src/engine/grid.asm"
    !if * > $7800 { !error "Character engine overlaps guard" }
} else {
!binary "build/stress/assets/sprites.bin"
}
* = $7900
!binary "build/stress/assets/hud.bin"
