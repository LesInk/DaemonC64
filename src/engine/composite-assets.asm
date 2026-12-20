; COMPOSITE memory placement. These are CPU addresses; the VIC sees bank
; offsets. Bank 1 hosts pixel phases 0/1, bank 3 hosts phases 2..7.
; $5800..$5aff is the treasure hash; $6000..$61ff stores compressed HUD art;
; $6200..$65ff holds two additional mutable color programs.
; $6700..$67ff holds bank-1 effects, and $6800..$6fff is occupancy.
; Keep executable code clear of mutable color programs and sprite images.
* = $4800
!binary "build/stress/assets/composite-low-fonts.bin"
* = $5b00
sized_art: !binary "build/stress/assets/composite-art.bin"
* = $5c00
c_pair_lookup: !binary "build/stress/assets/composite-lookup.bin"
* = $6000
!binary "build/stress/assets/composite-hud-lz.bin"
!if * > $6200 { !error "Compressed HUD overlaps color programs" }
* = $6640
; The HUD is 1600 bytes, leaving this former padding for staged row copies.
!source "src/engine/composite-stage-copy.asm"
!if * > $6700 { !error "Matrix preparation overlaps bank-1 sprites" }
* = $7200
c_color_template: !binary "build/stress/assets/composite-colors.bin"
* = $7400
c_upper: !binary "build/stress/assets/composite-upper.bin"
* = $7500
c_lower: !binary "build/stress/assets/composite-lower.bin"
* = $7600
c_effect_art: !binary "build/stress/assets/effects.bin"
!source "build/stress/assets/composite-copy.asm"
* = $3730
!source "src/engine/composite-color-record.asm"
!if * > $3780 { !error "Color record helper overlaps composite state" }
* = $3d20
; Benchmark results end at $3d1f; guard bytes begin at $3f00.
!source "src/engine/composite-prefill.asm"
!source "src/engine/composite-color-dirty.asm"
!if * > $3f00 { !error "Composite prefill overlaps benchmark guard" }
* = $c8d0
; Fit the rectangle helper between the last bank-3 copy kernel and $ca00.
!source "src/engine/composite-rect.asm"
!if * > $ca00 { !error "Composite rectangle code overlaps copy kernels" }
* = $7900
!binary "build/stress/assets/hud.bin"
* = $8000
; 128x128 composed vertical-pair cache: 16KB, updated when objects move.
!binary "build/stress/assets/composite-cache.bin"
* = $c000
!fill 2048,0
* = $d000
; CPU RAM beneath I/O/KERNAL. Monitor font checks explicitly read RAM bank.
!binary "build/stress/assets/composite-high-fonts.bin"
