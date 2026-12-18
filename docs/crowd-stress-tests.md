# Larger creature and projectile workload

The crowd tier tests **one player, eight creatures, and sixteen independently positioned point projectiles**. It retains the original frame-budget gate and the original eight-object scrolling tier.

## Current result

The fixed-camera quick suite passed all eight scenarios on NTSC and PAL on 2026-12-18. Each model measured 4,800 active frames after warmup, with zero missed frames or late split entries. Worst work was 13,539 cycles on NTSC and 13,537 on PAL. Including the 1,024-cycle bookkeeping allowance, minimum reserves were **14.81% NTSC** and **25.92% PAL**.

This establishes an initial larger-population baseline for active, preloaded rooms. It does not certify loading a new room without a pause, richer art, final combat/pathfinding, or a production music driver. The long acceptance profile remains pending.

The scrolling probe **failed**. Character-boundary updates required roughly 20,000-21,000 cycles and missed deadlines; PAL also encountered a boundary pixel-check failure during overload. The scrolling crowd tier has no accepted baseline. Keep it as a regression/performance experiment rather than declaring the larger scrolling workload supported.

## Commands

Watch or rerun the accepted workload:

```powershell
python tools/stress.py --tier crowd --model both --visible
```

The crowd tier defaults to `--camera fixed`. Its camera mode is printed and recorded in the report. All objects still move; only the camera is fixed. A room is prepared during warmup before active-frame measurement begins.

Exercise the unresolved scrolling workload:

```powershell
python tools/stress.py --tier crowd --camera scroll --model both
```

This currently returns failure when the frame gate is exceeded. Do not replace a passing fixed-room baseline with its results. Longer acceptance uses `--full`; shorter diagnostics can use `--frames N --warmup N`.

The original eight-object scrolling test is still the default:

```powershell
python tools/stress.py --model both
```

Its PRGs reproduce the original accepted binary hashes exactly; its baselines are unchanged.

## Movement and stress patterns

Every body has separate X/Y coordinates and signed velocities. Examples include diagonal movement, independent boundary bounces, periodic reversals, and homing decisions while positions continue updating each frame. Projectiles have separate coordinates and headings, with sixteen radial directions, changing launch directions, and different creature launch origins.

Scenarios include spread formations, a crowded horizontal band, convergence, crossing shots, radial bursts, reversals, sustained crowded-room load, and repeated hits on the player. Coincident positions and particles sharing a character cell are allowed. Overlapping particle pixels are combined; objects are not assigned artificial vertical lanes to avoid contention.

The reference model checks all nine bodies and sixteen projectiles, update counts, velocities, contact/respawn events, hardware X high bits, and final rendered pixels. It also checks that clearing an old particle does not leave stale pixels or erase another particle's new pixels. Up to sixteen particles were drawn in a frame in every quick-suite scenario; shared-cell composition was exercised.

The benchmark uses viewport-local integer coordinates and simplified collision rules. Points contact conservative terrain cells, the player placeholder, and the small software creature. Full weapon/faction rules, general creature-to-creature collision, world-coordinate integration, fractional movement, and expensive AI remain future workloads. These results do not promise the same cost for arbitrary future movement algorithms.

## Rendering and memory tradeoffs

- Hardware sprites display the player and seven larger creatures. Nine-bit hardware X positions cover the full viewport width.
- The eighth creature is a distinct **8 x 8-pixel software creature**, composed into up to four character cells. The test does not establish a budget for eight large software creatures.
- Sixteen **one-pixel projectiles** use a pool of sixteen dynamic glyphs. Multiple independent points can share a glyph. Larger bullets, arrows, trails, and explosions require additional measurement.
- Clear floor glyphs permit cheap point rendering. Richer floor textures would require more background composition work and a fresh budget.
- Back buffers cache terrain by coarse camera position. Before reusing a buffer, the renderer restores the original characters in the cells touched by the previous software layer. When the coarse position changes, it still performs a complete terrain copy; that is the current scrolling bottleneck.
- Four glyphs are reserved for the small creature and sixteen for particles. Each back buffer has at most twenty restoration entries. These capacities must change together if the workload grows.
- The extended binary uses `$3800-$3bff` for state, `$6800-$6fff` for phase masks, and `$7000-$77ff` for the software-object routines. It owns zero page while KERNAL is disabled. It fits stock C64 RAM without changing the original tier's binary.

## Baselines and failure controls

Accepted quick references are `tests/baselines/crowd-fixed-ntsc-quick.json` and `crowd-fixed-pal-quick.json`. The runner compares matching tier/camera configurations and rejects an incompatible reference. Profiling with `--profile-stages` adds diagnostic overhead and skips automatic baseline selection.

Run `python tools/check_stress_harness.py` to check the failure detector. In addition to the original five controls, it deliberately freezes one projectile; the independent reference must reject the missing updates even if the frame rate remains high.

Before supporting the larger population with scrolling, reduce or distribute coarse terrain-copy work and rerun the combined scenarios. Decorative particle limits may be adjustable, but essential creatures and gameplay projectiles must not silently disappear to make a timing result pass.
