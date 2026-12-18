# Character creatures, persistent loot, and sprite effects

This experiment is on `experiment/character-creatures`. The previous hybrid renderer is preserved on `experiment/hybrid-crowd`, commit `71b9211`. Both start from the shared benchmark baseline on `master`; this branch does not include the hybrid renderer's software-particle implementation.

## What is implemented

The player and creatures are 8x8 character graphics with whole-cell world positions. They move in 8-pixel steps. The default cadence is one actor turn every eight video frames, about 7.5 turns/second on NTSC and 6.3 on PAL. This deliberately changes movement style; it is not smooth one-pixel character animation.

Terrain, ground items, and actors are separate world layers. Rendering paints them in that order. Ground items have their own world coordinates, kind, and quantity, so an actor occupying the same cell does not erase the item. Actor occupancy blocks other actors; ground items do not block movement.

The prototype includes gold, keys, potions, and weapons. The scripted pickup scenario credits the inventory and removes the ground record only on explicit pickup. It then drops another item into the vacated test slot. Item records survive camera movement and offscreen periods. `grid_reset` starts a new test scenario; changing the camera does not reset the level's items.

The map remains 64x64 terrain tiles of 16x16 pixels. Actors and items use the finer 128x128 grid of 8x8 cells. The 32x18-character viewport therefore shows 32x18 actor cells, and each mini-map pixel covers 4x4 actor cells.

## Effects and intentional flashing

Hardware sprites are reserved for special effects. Every logical effect updates its position and direction on every video frame, including frames where it is not selected for display.

The initial scheduler displays up to eight effects per frame and rotates fairly through the list:

| Logical effects | Maximum interval between appearances | Approximate per-effect display rate, NTSC / PAL |
| --- | --- | --- |
| 8 | 1 frame | 60 / 50 Hz |
| 16 | 2 frames | 30 / 25 Hz |
| 24 | 3 frames | 20 / 17 Hz |
| 32 | 4 frames | 15 / 13 Hz |

These are display-policy limits, not performance acceptance for every population. The 24-effect quick suite maintained its frame cadence but failed the NTSC 10% reserve gate. Sixteen effects are the accepted default.

This is frame cycling, with the visible flashing the user proposed. It does not yet reuse sprites at different vertical positions within one frame. The same-band scenarios deliberately put effects on the same raster band, where eight hardware sprites cannot display every effect together. Creatures and items do not participate in the sprite rotation.

## Keeping the video-frame budget

The video/effect loop runs every native video frame. A complete replacement board is prepared offscreen in bounded jobs:

1. Three jobs copy six terrain rows each.
2. Ground-item batches paint up to sixteen records per job.
3. Actor batches paint up to sixteen records per job.
4. The raster handler reveals the completed board atomically.

At the default population this is five jobs and adds **five video frames of presentation latency** after a logical actor turn. Subsequent boards still appear eight frames apart. At the maximum configured item/actor capacities it takes seven jobs, which is why the current minimum actor period is eight frames. Input feel and presentation latency need evaluation before this becomes a playable game loop.

The camera can be fixed or move in 8-pixel steps. Its position is captured with each board generation so terrain, items, and actors use the same view. This experiment does not implement smooth pixel scrolling. Effects continue animating while a board is being prepared.

The initial implementation repainted the whole board each video frame and failed timing. The staged version passed. PAL testing also caught interrupt masking during benchmark bookkeeping; ordinary character-tier bookkeeping now permits raster interrupts, with interrupts frozen only for final result capture.

## Run the experiment

```powershell
python tools/stress.py --tier characters --model both --visible
```

This runs the scripted demo/test, including the grid-step camera. To keep the camera fixed, add `--camera fixed`.

Stress knobs are `--creatures` (1..31), `--effects` (1..32), `--items` (4..32), and `--step-period` (8, 16, or 32 frames). Non-default combinations are experiments until they pass their own timing/state checks and receive matching baselines. The bounds describe storage capacity, not a frame-rate guarantee. Physical player controls remain a separate integration task.

The original eight-object scrolling benchmark remains available without `--tier characters`; its compiled binary hashes are unchanged.

## Validation results

Accepted quick configuration: one player, eight creatures, sixteen ground-item records, sixteen logical effects, eight-frame actor period, and grid-step camera. Each model measured 4,800 active video frames after warmup.

| Model | Missed frames / late splits | Worst work cycles | Minimum reserve including 1,280-cycle allowance |
| --- | --- | --- | --- |
| NTSC | 0 / 0 | 13,400 | 14.13% |
| PAL | 0 / 0 | 13,400 | 25.32% |

The reference simulation checks world positions, blocked movement, actor occupancy, every ground-item record, inventory quantities, all effect updates, fair display selection, published board generations, and complete rendered character layers. It distinguishes the current logical state from the older, fully published board snapshot.

Two extra publication checkpoints inspect the same gold item directly:

- Turn 1: a creature's character covers the cell; the ground record still contains gold with quantity seven.
- Turn 2: the creature has left; the cell shows the gold character again, with the same kind and quantity.

The pickup/drop scenario finished with inventory totals `[21 gold, 3 keys, 3 potions, 2 weapons]`, eleven pickups, and eleven subsequent drops. This is a deterministic fixture, not final loot generation or inventory UI.

`python tools/check_stress_harness.py` validates seven deliberate failures, including a renderer that deletes covered treasure and a scheduler that permanently omits half its effects. The original overload, long-stall, watchdog, scroll-seam, and incompatible-baseline controls remain.

The 24-effect quick run had zero missed frames but only 8.66% minimum reserve on NTSC; it is not promoted as a cross-standard baseline. The long `--full` acceptance profile has not been run for this track.

## Memory and remaining work

The actor occupancy bitmap uses 2 KB at `$6800-$6fff`. Sparse item records avoid a second full world-sized item grid. Character actor/item art is loaded at `$5200` and copied to both character sets. The new routines occupy unused bitmap space at `$7000-$77ff`, outside the bitmap HUD's displayed rows. The code fits stock C64 RAM.

This remains an assembly block-out benchmark. Production controls, combat, AI/pathfinding, dynamic effect spawning, room-loading transitions, audio, and final art need to join the tests as they are implemented. Rendering selection must remain separate from effect/gameplay simulation.
