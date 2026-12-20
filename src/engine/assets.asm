!if COMPOSITE {
    !source "src/engine/composite-assets.asm"
} else {
!if SIZED = 0 {
* = $5000
!if GRID {
    !binary "build/stress/assets/effects.bin"
    * = $5200
grid_art: !binary "build/stress/assets/grid-chars.bin"
!if SIZED = 0 {
    * = $7000
    !source "src/engine/grid.asm"
    !if * > $7800 { !error "Character engine overlaps guard" }
}
} else {
!binary "build/stress/assets/sprites.bin"
}
}
!if SIZED {
    !source "build/stress/assets/sized-copy.asm"
    * = $7300
sized_art: !binary "build/stress/assets/sized-art.bin"
}
* = $7900
!binary "build/stress/assets/hud.bin"

!if SIZED {
    * = $8000
    !binary "build/stress/assets/sized-cache.bin"
    * = $c000
    !binary "build/stress/assets/sized-bank.bin"
}
}
