* = $5000
!if CROWD {
    !binary "build/stress/assets/sprites-crowd.bin"
    * = $6800
crowd_masks: !binary "build/stress/assets/soft-creature.bin"
    * = $7000
    !source "src/engine/crowd.asm"
    !if * > $7800 { !error "Crowd module overlaps guard" }
} else {
    !binary "build/stress/assets/sprites.bin"
}
* = $7900
!binary "build/stress/assets/hud.bin"
