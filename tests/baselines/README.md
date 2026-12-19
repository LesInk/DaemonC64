# Block-out regression baselines

Initial quick baselines measured on 2026-12-18 with ACME 0.97 and GTK3 VICE 3.8 C64SC at stock speed, warp disabled. Each model ran eight scenarios with 120 warmup and 600 measured frames per scenario. All frame/state/memory/pixel checks passed. Source was in a dirty working tree; the recorded PRG SHA-256 identifies the measured binary.

| Model | Measured frames | Missed frames / late splits | Worst work cycles | Minimum reserve including 1,024-cycle allowance |
| --- | --- | --- | --- | --- |
| NTSC | 4,800 | 0 / 0 | 13,888 | 12.77% |
| PAL | 4,800 | 0 / 0 | 13,845 | 24.35% |

The five harness controls also passed: injected overload, a stall exceeding a 16-bit timer period, an incomplete run, the one-scanline scroll seam, and an incompatible baseline all returned failure as intended. A compatible short reference comparison returned success.

The user independently reran `python tools/stress.py --model both --visible` on 2026-12-18. All 16 scenario/model combinations and baseline comparisons passed with zero missed frames or late splits. Minimum reserves were 12.77% NTSC and 23.91% PAL; local reports are under `build/stress/20261218-023201/`. The original baselines are retained.

These baselines cover the current two-pattern terrain renderer, map, eight-sprite load, incremental block-out HUD, and simple SID update. They do not certify richer production art, full AI/combat, music, loading, final controls, or arbitrary workloads. The long 18,000-frame-per-scenario acceptance profile has not yet been run.

Run `python tools/stress.py --model both` to compare against these files automatically. Cost changes are reported; insufficient headroom, missed deadlines, and unexpected deterministic state changes fail. Small cycle differences can arise from interrupt/instruction alignment.

Update baselines only after reviewing the intended change, reports, and screenshots. Do not overwrite them automatically on regression. See [runner instructions](../../docs/running-stress-tests.md).

## Character-creature track

The `characters-c8-e16-i16-s8-grid-*` quick baselines cover one character player, eight character creatures, sixteen ground-item records, sixteen frame-cycled sprite effects, an eight-frame actor cadence, and an eight-pixel-step camera. Both models passed eight scenarios and 4,800 measured active frames with zero missed frames or late split entries. Worst work was 13,400 cycles, with minimum reserves of 14.13% NTSC and 25.32% PAL including a 1,280-cycle allowance.

Two publication probes verified the same gold item before and after a creature uncovered it: the ground payload stayed kind 1, quantity 7, and the displayed character changed from creature to gold. The pickup/drop fixture verified all four inventory categories. Effect scheduling checked every logical effect's updates and appearances, with at most two frames between appearances for sixteen effects.

Run `python tools/stress.py --tier characters --model both` to compare these baselines. Complete boards are prepared and published through a five-frame pipeline; actor poses step every eight frames. The video/effect loop is native 60/50 Hz, and sprite effects intentionally flash when more than eight are active.

The hybrid crowd approach is saved separately on `experiment/hybrid-crowd` at `71b9211`. Its files are not part of this branch. The original default benchmark still reproduces its accepted binary hashes.

All seven harness controls passed, including deleted treasure and starved effects. Twenty-four effects held frame cadence but failed the NTSC 10% reserve gate (8.66% minimum), so that larger configuration has no cross-standard baseline here. The long acceptance profile remains pending. See [character-creature details](../../docs/character-creatures.md).


## Sized-creature / smooth-camera track

The `sized-c8-e16-i16-s32-scroll-*` baselines cover a 2?2 player, eight creatures with mixed 1?1/2?2/3?3 footprints, sixteen 1?1/2?2 ground records, and sixteen rotating logical effects. The player steps every eight video frames; creatures take staggered turns over 32 frames. Camera motion is one pixel per video frame in both axes.

Both quick suites passed all eight scenarios and 4,800 measured frames with zero missed frames or late split entries. Worst work was 13,939 cycles on NTSC and 13,951 on PAL; minimum reserves were 10.97% / 22.51%, including the 1,280-cycle allowance. The fixed header bank-switch scanline and all 144 playfield scanlines outside sprite bounds are checked, alongside full-world layers, occupancy, all eight font phases, and logical effects.

Run `python tools/stress.py --tier sized --model both` to compare these files. The earlier default and character-tier binaries remain byte-identical. The approved one-cell demo is preserved at `c7253cb` on `checkpoint/character-grid-demo`. See [sized-creature details](../../docs/sized-creatures-and-scrolling.md). Long acceptance remains pending.

All nine harness failure controls passed, including anchor-only collision and frozen vertical pixel phase.
