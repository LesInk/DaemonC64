# Camera anchors and the 100-monster tour

Run the separate assembly benchmark in VICE 3.8 from the project root.

```powershell
python tools/stress.py --tier anchors --model both
python tools/stress.py --tier anchors --visible
```

The first command checks NTSC and PAL at stock speed. The second shows
the scripted NTSC tour and closes the emulator when the checks finish.
Use `--build-only` for the PRG alone. The runner writes a per-model
`stress.prg`, assembly listing, `tour.png` and `results.json` under the
reported build directory. The playable target remains separate.

## What the camera does

A single 64 by 64 tile level has 128 by 128 character cells. The 32 by 18
view can show neighboring chambers at its edges. Walls define the rooms.
The camera centers below are measured in character cells.

| Anchor | Center | Geometry | Travel from center room |
| --- | --- | --- | --- |
| 0 | 32,48 | Octagonal starting chamber | Home |
| 1 | 52,38 | Upper right, rectangular | 40 scroll frames |
| 2 | 48,56 | Lower right, clipped corners | 32 scroll frames |

The knight walks from 0 to 1, back to 0, to 2 and back to 0. A door
matches the current anchor, player position and direction of travel.
The walk script supplies cardinal directions. Its reserved lane keeps a
wandering monster from blocking this regression route. Beyond the three
chambers, most of this stress level is open space.

At a crossing, the game clock stops. Monsters and the player retain their
positions, projectiles are hidden and held, and the HUD waits. Fourteen
video frames prepare a snapshot of the swept area. The camera then moves
four pixels horizontally and two vertically per frame. The two transitions
including preparation take about 0.90 and 0.77 seconds on NTSC or 1.08 and
0.92 seconds on PAL. The current kernel supports these 2:1 diagonals up to
20 by 10 cells. Other slopes and longer pans need additional work.

## Simulation and drawing

- The 2x2 knight steps every eight gameplay frames. Every 32 gameplay
  frames, each of 56 goblins (1x1), 34 skeletons (2x2) and 10 dragons
  (3x3) gets one turn. Three or four monsters take a turn each frame.
  Offscreen monsters follow exactly the same rules. They attempt a cardinal
  step and turn clockwise when blocked. This measures movement and collision
  costs. Chasing, pathfinding, combat damage and projectile hits are future work.
- Each moving actor restores its saved ground cells before capturing the
  destination. Twelve persistent drops use gold and potion icons (1x1)
  and composite swords and shields (2x2). The test includes covering gold
  and revealing it. There is no inventory or pickup logic in this target.
- Draw only changed visible cells while stationary. The lower border
  commits the glyph and color together. Art has a fixed color per glyph
  type in this experiment. Blank dragon components remain solid. Vertical
  scrolling uses a shared foreground color for the two halves of a cell.
- All 32 independent viewport projectiles update every gameplay frame.
  Eight hardware sprites rotate through the pool, so each appears once
  every four frames. Expect flicker. Use `--effects 8` through
  `--effects 32` to compare loads. The visible sprites and decorative HUD
  model presentation costs without a full combat or audio system.

## Verification

Quick profile on VICE 3.8, 32 warmup and 1,000 measured frames per model.
The CPU budget includes a 1,280-cycle tail and requires at least 10% spare.

| Model | Peak work cycles | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: |
| NTSC | 13,231 | 15.12% | 0 | 0 |
| PAL | 13,233 | 26.17% | 0 | 0 |

Across 1,032 total frames, 832 gameplay ticks gave each monster 26 turns.
All 100 moved. Of 2,600 attempts, 2,483 succeeded and 117 were blocked.
2,316 successful moves ended offscreen. Sixteen distinct monsters were
visible across the sampled views. This measures a distributed population,
not a crowd of 100 simultaneously on screen.

The Python reference simulates full rectangles with a separate ground
layer and occupancy set. At 26 checkpoints and the final capture, the
runner compares positions, turns, world contents, camera phase, glyphs,
colors and projectile state. It checks the four fonts, memory guards,
minimap marker address, video timing and final playfield pixels outside
sprite boxes. Use `--frames 97` with default warmup to end partway through
the first pan for a moving pixel capture. The deliberate `--starve-effects`
control must fail. Use `--full` for 18,000 measured frames.

## Implementation notes

- `tools/anchor_level.py` defines chamber geometry, population, route,
  trigger records and the map used by the HUD. `tools/anchor_reference.py`
  supplies the independent movement and projection checks.
- `src/engine/anchors.asm` schedules the shared gameplay and video clocks.
  The unrolled screen copy uses the NMOS 6510 LAX indirect-indexed opcode.
  The raster has already fetched each row before its replacement is written.
- `anchor-movement.asm` checks the leading edge of each footprint. Stable
  IDs index the nine saved cell planes. `anchor-camera.asm` prepares
  pairs in a 64-byte stride buffer, using four resident pixel-phase fonts.
- `anchor-assets.asm` places the screen at $4400, sprites at $5000, fonts
  at $4800/$5800/$6000/$6800, and the header font at $7000. World data
  occupies $8000-$bfff. Frozen rows, underlays and the pair table occupy
  $c000-$cfff. Movement and camera code execute in RAM beneath the KERNAL.
