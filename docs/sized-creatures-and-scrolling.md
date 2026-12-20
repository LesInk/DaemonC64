# Sized creatures and smooth scrolling

This document describes the historical `--tier sized` benchmark.
The [playable camera](cavern-combat.md#hardware-scrolling) uses hardware
vertical scrolling and a single playfield character set.

The approved one-cell demo is saved at `c7253cb` on both `experiment/character-creatures` and `checkpoint/character-grid-demo`. New work is isolated on `experiment/sized-creatures`.

## Current block-out

- Player: 2×2 characters (16×16 pixels), moving in 8-pixel steps every eight video frames.
- Creatures: a mixture of 1×1, 2×2, and 3×3 characters. Each gets one turn per 32 video frames; their turns are staggered.
- Ground treasure: gold and potions are 1×1; keys and equipment are 2×2.
- Terrain, ground records, and actors remain separate. Every occupied character cell participates in collision, and creatures cannot overlap each other or walls. Moving creatures restore the treasure beneath their entire former footprint.
- The camera moves one pixel per video frame in the horizontal and diagonal scrolling scenarios. Whole-cell actor movement remains independent of camera movement.
- Sixteen logical sprite effects update every video frame; eight are selected fairly for display. Each effect appears every second frame. This scripted effect workload uses viewport coordinates; world-anchored combat effects remain an integration task.

The map remains 64×64 terrain tiles / 128×128 character cells. The header and five-row HUD stay fixed. The playfield remains 18 character rows tall, with a 33-column backing matrix providing the extra horizontal edge needed for a 32-column view. Vertical edge pixels combine the current and following world cell.

The art is deliberately tiled programmer art: a large actor currently repeats its identifying glyph over its footprint. This establishes size, collisions, layers, and scrolling; it is not final multi-tile creature artwork.

## Run it

```powershell
python tools/stress.py --tier sized --model both --visible
```

Omit `--visible` for automated runs, or use `--build-only` to assemble without launching. VICE 3.8 is the preferred emulator. The test is scripted; physical input has not been integrated.

The initial population is one player, eight creatures, sixteen ground records, and sixteen effects. Up to eight creatures, 32 effects, and 32 item records fit the current experiment's data structures, but non-default workloads need their own timing validation. The sized tier uses a fixed 32-frame creature period; `--step-period 32` may be supplied explicitly. The player retains its independent eight-frame period.

## Rendering and timing

The playfield uses VIC bank 3 (`$c000-$ffff`), with eight precomputed font phases for vertical scrolling. Horizontal scrolling uses `$d016`. `$d011` stays fixed, keeping the text and bitmap HUD splits stable. The raster handler switches back to the original bank for the header and HUD.

Nine base glyphs produce 81 possible vertical pairs. All eight pixel phases are stored in RAM, so scrolling does not regenerate their pixels during a measured frame. Two screen matrices occupy unused lower font halves; sprite data occupies unused font tails. The header uses a small remapped alphabet whose final scanline is blank in every playfield font, preventing garbage on the line where banks switch. A combined world-pair cache remains at `$8000-$bfff`. The old `$c000` terrain array is replaced by deterministic terrain lookup in this experiment.

Changing the artwork substantially requires another memory/glyph-budget assessment. The current nine-glyph alphabet is a block-out constraint, not a promise that arbitrary final art fits this layout.

Screen matrices are copied on alternate frames and whenever the camera crosses a character boundary. Actor updates occupy other frame slots. A creature's complete footprint is changed before the next matrix is copied; movement becomes visible about two video frames later. Camera phases advance each frame, including frames without a matrix copy. The benchmark runs the video/effect loop at the native NTSC/PAL cadence.

Ground cells are indexed by a small hash table, avoiding a scan of every treasure record for every restored character. Rectangle occupancy uses row masks. Minimap and skill work is scheduled away from the camera-copy peaks; effect direction changes are staggered too.

## Verification

The independent reference model checks every actor coordinate and size, complete footprint occupancy, blocked moves, all item records and quantities, inventory/pickup fixtures, effect updates and fairness, and all 16 KB of composed world pairs. It also checks the displayed matrix's older publication generation and all eight precomputed font phases.

Screenshots are checked across all 144 playfield scanlines outside the eight displayed sprite bounding boxes. Header alignment, memory guards, HUD colors, and the minimap marker are checked separately. The same gold record is inspected while covered and after it reappears.

The standard gate still requires zero missed frames, zero late raster splits, and at least 10% reserve after a 1,280-cycle allowance. No final-game performance guarantee follows from this block-out: production AI, combat, spawning, audio, controls, and richer art must join the workload as they are implemented.

Accepted quick results (600 measured + 120 warmup frames per scenario, eight scenarios per model):

| Model | Missed frames / late splits | Worst work cycles | Minimum reserve including allowance |
| --- | --- | --- | --- |
| NTSC | 0 / 0 | 13,939 | 10.97% |
| PAL | 0 / 0 | 13,951 | 22.51% |

The pickup/drop fixture finished with 35 gold credited, five pickups, five subsequent drops, and twelve ground-item reappearances. The same inventory and world-state checks passed on both standards. This fixture currently exercises gold pickup; the larger item footprints are verified in the world composition and restoration checks.

Accepted summaries are in `tests/baselines/sized-c8-e16-i16-s32-scroll-*-quick.json`; raw local reports/screenshots are under `build/stress/sized-accepted-quick/`. The runner compares these matching baselines automatically. The long `--full` acceptance profile remains pending.

## Deliberate failures

`--point-collision` deliberately checks only an actor's anchor cell. `--freeze-scroll` freezes the vertical pixel phase. Both require `--tier sized` and must fail the reference checks. The existing overload, watchdog, scroll-seam, treasure-erasure, effect-starvation, and baseline-mismatch controls remain available in their original tiers.

All nine deliberate-failure controls passed on this branch, including the two new footprint/scroll controls.
