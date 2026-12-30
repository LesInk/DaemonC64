# DaemonC64 project plan

## Current game

Build the single-player Commodore 64 game in ACME assembly. The playable
game and the scripted benchmarks share [src/DaemonC64.asm](src/DaemonC64.asm)
and the modules in `src/engine/`. The [runner](tools/stress.py) generates
assets, assembles the selected program and writes outputs under `build/`.

Run `python tools/stress.py --tier dungeon --play` from the repository root.
Use GTK3 VICE 3.8 C64SC with a proportional 1351 mouse on port 1. See
[controls](docs/controls.md) for movement, combat, inventory and travel.

| Release | Milestone |
| --- | --- |
| v0.01 | [Cavern combat](docs/cavern-combat.md), procedural dungeon, shop, equipment, map and settings |
| v0.02 | [Hardware scrolling](docs/cavern-combat.md#hardware-scrolling), [64 floors, eight layouts and 24 monster types](docs/depths.md) |
| v0.03 | [Seven equipment rarities, item powers, attributes, damage types and treasure](docs/equipment.md) |
| v0.04 | [15 floors and a final showdown](docs/depths.md), [XP and stat allocation](docs/equipment.md), town portals and distinct enemy projectiles |
| v0.05 | [DaemonC64](docs/release-0.05.md), three difficulties, campaign saves, elite monsters and a [Windows installer](installer/README.md) |
| v0.06 | [In-game loading and quick equip](docs/release-0.06.md), improved mouse input, new battle and victory music, and two optimization passes |
| v0.07 | [Windows startup and title controls](docs/release-0.07.md), windowed shortcut, focus handling and a visible crosshair |
| v0.08 | [Fullscreen mouse capture](docs/release-0.08.md) after keyboard focus, high-DPI pointer fix and manual capture in windowed mode |

Version 0.05 adds [gear levels and prices](docs/equipment.md#item-levels-and-prices),
stronger monsters, 2x2 gates and equipment drops, a character sheet in town,
two defensive skill effects, lingering fire and three SID tracks.
Shop stock follows dungeon depth. The [XP target](docs/equipment.md#leveling-up)
grows by 15% per level. Hold Shift while clicking to shoot from your
position, and press Space to close both sheets.

The [balance review](docs/balance.md) records the fight trials and tuning
targets. Normal play now has depth-based damage, limited mitigation, four elite traits,
timed shield blocks, a death penalty and a three-phase final encounter. Use the development
build for unrestricted travel and in-place resurrection.

The [v0.05 release](docs/release-0.05.md) adds a title, difficulty selection,
two support spells, gear comparison, persistent floor records, optional saves
and a victory summary. Keep the entire game in each video standard's PRG.
Only saving and restoring a character need disk access.

## Priorities

- Use the [resident memory budget](docs/capacity.md#resident-game) to
  plan new items and equipment handling. Check the printed free space after each playable build.
- Keep movement at the video frame rate, about 60 Hz NTSC and 50 Hz PAL.
  Defer decorative HUD work when needed. Keep off-screen monster positions,
  collision footprints and behavior independent of the visible display.
- Check denser encounters, simultaneous projectiles and returning to rooms
  with active monsters. Review the [RAM budget](docs/capacity.md) before
  expanding the resident game.
- Playtest item balance, movement and held attacks with the current mouse
  controls. Compare a field-only run with a visit to town before the boss.
- Run the [long benchmark profile](docs/running-stress-tests.md) before
  claiming long-run acceptance. Keep the [approved baselines](tests/baselines/README.md)
  for comparisons.

## Verification

Run each command separately from the repository root. Add `--model both`
to cover NTSC and PAL.

| Command | Coverage |
| --- | --- |
| `python tools/stress.py --tier dungeon --play --build-only` | Assemble the playable PRG without starting VICE |
| `python tools/stress.py --tier dungeon --check-play` | Stock-speed combat, controls, exploration and frame timing |
| `python tools/stress.py --tier dungeon --check-depths` | Floor tour, tactics, portals, fire and victory |
| `python tools/stress.py --tier dungeon --check-balance` | Full-health Daemon trials against staged characters |
| `python tools/stress.py --tier dungeon --check-builds` | Five builds at six levels in the final arena |
| `python tools/stress.py --tier dungeon --check-campaign` | [Progression](docs/balance.md#from-the-first-floor-to-the-final-fight) with staged kills on 15 live floors, XP and gear carryover, then a live arena fight |
| `python tools/stress.py --tier dungeon --check-campaign 48 --restock` | Sample field supplies and pay for refills before the arena. Use `--field-supplies` to skip the shop |
| `python tools/check_saves.py` | Create and replace a save, reboot and restore it, revisit a floor, reject bad or missing files on both models |
| `python tools/stress.py --tier dungeon --check-gear` | Equipment, drops, damage, XP and stat allocation |
| `python tools/stress.py --tier dungeon` | [Scripted room tour](docs/full-dungeon.md) with 255 monsters and 32 projectiles |

The stock-speed test requires zero missed frames, zero late screen splits
and at least 10% reserve after the timing allowance. The earlier
[benchmark tiers](docs/running-stress-tests.md) still exercise separate
rendering and collision workloads.

After editing Markdown, run `python tools/build_docs.py` and
`python tools/build_docs.py --check`. Commit the [offline pages](html/index.html)
with their sources.
