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
