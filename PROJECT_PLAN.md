# Diablo64 Project Plan

_Last updated: 2026-12-20_

## Purpose
Use this document to capture project intent, current focus, and outstanding work. Review it at the start of each session and update the sections below with fresh status notes.

## Vision & Context
- Target platform: Commodore 64 (C64)
- Development direction: stay with ACME assembly and stabilize the prototype before considering C programming.
- Current artifacts: ACME stress targets in `src/stress.asm` / `src/engine/`, legacy playable `src/main.asm`, deferred `src/main.c`, and generated builds under `build/`.

## Active Goals
The `experiment/hardware-vertical-scroll` branch replaces paired scrolling fonts with VIC-II fine scrolling. See [camera operation](docs/cavern-combat.md#hardware-scrolling) and the [updated RAM budget](docs/capacity.md). The v0.01 tag preserves the previous camera.

The playable [cavern combat](docs/cavern-combat.md) build is on `main`. The town and inventory milestone is preserved at `1d314d8`. The previous combat demo is preserved at `de8a94f`. The game now opens in the town shop and generates the dungeon on the 6510. See [capacity and next steps](docs/capacity.md). Run `python tools/stress.py --tier dungeon --play` for the game or `python tools/stress.py --tier dungeon --check-play --model both` for interactive regression tests. The [controls](docs/controls.md) include WASD, both 1351 buttons, six powers, potions and map mode. The preceding mouse demo is preserved at `28fc7c5` on `experiment/mouse-aim`.

The [full dungeon](docs/full-dungeon.md) benchmark is preserved at `9cc90f3` on `experiment/mixed-room-sizes`. The tour visits 57 rooms of nine sizes with 255 persistent monsters and 32 projectiles. The original 144-room layout remains at `a291a61` on `experiment/full-dungeon`. The smaller [camera anchors](docs/camera-anchors.md) workload is preserved at `4433556` and remains available as `--tier anchors`. The continuous composite-art renderer is preserved at `e50a672` on `experiment/composite-art` with its known timing failures. The approved sized demo is saved at `577ce2a` on `checkpoint/sized-creatures-demo` and `experiment/sized-creatures`. The approved character-grid demo is preserved at `c7253cb` on `checkpoint/character-grid-demo` and `experiment/character-creatures`. The earlier hybrid crowd renderer remains on `experiment/hybrid-crowd` (`71b9211`). See [sized creatures and smooth scrolling](docs/sized-creatures-and-scrolling.md).

1. Continue engine development in ACME assembly, with a separate stress PRG; integrate the validated engine into the playable target later.
2. Stabilize screen rendering, sprite movement, and joystick input.
3. Keep the build and launch workflow reliable with VICE 3.8 and document verified behavior.
4. Maintain movement at the video frame rate (approximately 60 Hz NTSC / 50 Hz PAL); schedule UI work around that requirement.
5. Develop room-to-room play first and test smooth scrolling early against a representative frame budget. See [display and performance design](docs/display-and-performance.md).
6. Support many persistent off-screen 1x1, 2x2, and 3x3 creatures. Keep the world entity pool separate from bounded visible render records; culling must preserve behavior state and collision footprints. Add off-screen population/reentry stress coverage during gameplay integration.

## Immediate Next Actions
- Current stress command: `python tools/stress.py --tier dungeon --model both`. Add `--visible` to watch the scripted tour.
- [x] Populate the full level and check all 144 camera positions, including the outer corridors.
- [x] Merge rooms in all nine sizes from 1 by 1 to 3 by 3 and check room labels across internal pans.
- [x] Exercise 100 persistent mixed-size monsters, 32 projectiles and a 2?2 player crossing between three camera anchors.
- [x] Check the 1351, HUD and mana in VICE with `python tools/stress.py --tier dungeon --check-play --model both`.
- [x] Add free navigation with solid monsters and remove the scripted lane in walk mode.
- [ ] Test denser encounters and projectile hits before treating this as a combat budget.
- Earlier continuous artwork review command: `python tools/stress.py --tier sized --composite-art --model ntsc --visible`. Without the flag, the demo still uses repeated placeholders.
- [x] Preserve the approved sized-creature demo at `577ce2a` before changing its artwork.
- [x] Record the corrected [composite artwork and per-object color requirements](docs/composite-art.md).
- [x] Replace repeated placeholders with complete multi-tile knight, creature, sword, and shield pictures, with per-object colors.
- [ ] Reassess the charset/scrolling memory layout and validate the actual composite-art/color workload on NTSC/PAL.
- [x] Preserve the approved one-cell demo before the new track.
- [x] Prototype mixed 1?1 / 2?2 / 3?3 creatures, a 2?2 player, and 1?1 / 2?2 layered treasure.
- [x] Implement native-frame horizontal and vertical pixel scrolling with fixed header/HUD splits.
- [x] Validate and record sized-tier quick timing baselines on both video standards.
- [x] Preserve the hybrid experiment on its own branch before trying an alternate renderer.
- [x] Prototype character-grid player/creatures, persistent layered ground items, and fair frame-cycled sprite effects.
- [x] Validate the default character tier on NTSC/PAL, including grid-step camera movement, treasure cover/reveal, pickup/drop quantities, and effect fairness.
- [ ] Evaluate interactive input feel: the older tier has five-frame board latency; the sized tier targets two-frame actor presentation latency and preserves an eight-frame player cadence.
- [x] Implement the separate [block-out stress-test PRG and runner](docs/running-stress-tests.md), with deterministic workloads and deadline/state checks.
- [x] Save validated quick NTSC/PAL baselines with zero missed frames and at least 10% reserve; verify five deliberate-failure controls.
- [ ] Run the long acceptance profile and add production features to the suite as they replace placeholders.
- [x] Mock up the 2-row top, 18-row playfield, and 5-row HUD; assess a 32-column dungeon and mini-map placement.
- [x] Test WASD movement and powers 1-6 separately from the original joystick prototype.
- [ ] Establish a stationary room with stable raster splits and frame-synchronized movement, then add room transitions and an early scrolling stress test.
- [ ] Either finish true double buffering in `src/main.asm` or stop flipping `$D018` each frame until both screen pages are maintained.
- [x] Choose ACME assembly as the active development path; defer the C/CC65 migration.
- [x] Compile the current prototype with `ninja -C build -v`.
- [x] Launch the compiled PRG with VICE 3.8 and confirm program startup.
- [x] Document current game controls in `docs/controls.md`.
- [ ] Playtest movement, diagonal input, and held fire; record the user's host input mappings.
- [ ] Align editor launch settings with the ACME build and preferred VICE 3.8 emulator.

## Blockers / Risks
- Assembly path currently flips the visible VIC text page without maintaining both buffers, which is likely to cause blank/stale frames.
- Movement and fire behavior still need explicit playtesting.
- VS Code CC65 launch settings are out of sync with the checked-in build flow (`make` launch config, no `Makefile`, missing `compile_commands.json`).
- Launching VICE inside the restricted sandbox can fail or hide its window; use a visible desktop launch outside the sandbox.

## Notes & Decisions
- Keep `${defaultBuildTask}` label unchanged so launch configs continue to work.
- `src/main.asm` remains the active source. Keep `src/main.c` as a deferred experiment; do not switch toolchains until the user chooses to revisit C.
- Use GTK3 VICE 3.8 (C64SC) and preserve the user's configured controls.
- Use `build/` directory for all generated binaries and reports.
- Single player, no companions. Prioritize movement over decorative UI updates; final viewport width and scrolling performance remain subject to validation.
- Starting world map: 64 x 64 tiles of 16 x 16 pixels; mini-map: 32 x 32 pixels, one pixel per 2 x 2 tiles.

## Recent Activity Log
| Date       | Update |
|------------|--------|
| 2025-11-03 | Initial plan created; outlined steps to migrate to CC65 toolchain. |
| 2026-03-09 | Initialized local git repository and committed baseline import. |
| 2026-03-09 | Hardened `src/main.asm` with jump-table bounds checks and safer CIA keyboard scan setup. |
| 2026-03-09 | Confirmed VICE launch command from WSL using PowerShell `Start-Process` with quoted PRG argument. |
| 2026-04-04 | Static review found incomplete VIC page flipping in `src/main.asm`, stale CC65/editor config, and a dormant bounds bug in `src/main.c`. |
| 2026-12-18 | Verified ACME build and VICE 3.8 startup, added controls documentation, and chose to continue assembly development before C. |
| 2026-12-18 | Built a separate assembly block-out benchmark and automated runner. Quick suites passed NTSC/PAL with zero missed frames; minimum reserves were 12.77% / 24.35%. Saved initial baselines and verified overload, timer saturation, watchdog, scroll-seam, and baseline-mismatch rejection. Long acceptance remains pending. |
| 2026-12-18 | Saved hybrid crowd work as `71b9211` on `experiment/hybrid-crowd`; forked `experiment/character-creatures` from the shared baseline. Character actors, persistent loot, grid-step camera, and sixteen frame-cycled effects passed quick suites with zero misses/late splits and minimum reserves 14.13% NTSC / 25.32% PAL. Twenty-four effects held cadence but failed the NTSC 10% reserve guard. |
| 2026-12-19 | Preserved the approved demo on `checkpoint/character-grid-demo`; implemented mixed actor/item footprints and native-frame pixel scrolling on `experiment/sized-creatures`. Quick suites passed both models with zero misses/late splits and minimum reserves 10.97% NTSC / 22.51% PAL. Fixed the bank-switch header seam and added full-playfield pixel checks. Original benchmark binaries remain unchanged. |

## Session Close Notes (2026-03-09)
- Current playable path remains ACME + `src/main.asm` as defined in `project-config.json`.
- Crash-risk mitigations landed in assembly path:
  - Pattern dispatch now bounds-checks indexes before jump-table use.
  - Keyboard scan now configures CIA data-direction registers and uses explicit row masks.
- Local commits now capture baseline + crash hardening; current working tree should be clean after final commit.
- Next recommended debug target if crash persists: verify VIC memory register toggling (`$D018`) logic and CIA2 bank write masking (`$DD00`).

## Session Close Notes (2026-04-04)
- Session outcome was review-only; no code changes were made outside this planning document.
- Highest-priority runtime issue: `src/main.asm` flips `$D018` every loop, but rendering still writes only to `$0400`, so the second text page is not being maintained.
- Tooling state is inconsistent: the repo still builds through ACME, while the documented next path is CC65; VS Code also contains a CC65 launch entry that calls `make` even though no `Makefile` is present.
- Dormant C migration risk remains in `src/main.c`: the disabled screen-fill loop starts `yCoord` at 25, which would index past the 25-entry offset tables if re-enabled.
- Local shell check during review did not find `acme` or `cl65` on `PATH`, so build/run status was not re-verified in this session.
- Recommended starting point next session: pick one near-term executable target.
  (1) Stabilize the current ACME/assembly build and fix the page-flip bug.
  (2) Complete the CC65 switch and remove stale ACME-oriented editor/debug settings.

## Parking Lot
- Revisit C/CC65 migration only after assembly work and a new user decision; earlier migration tasks above are historical context.
- Assess whether sprite logic in `src/main.asm` should be ported to C or integrated via inline assembly.
- Evaluate need for automated tests or regression checks (e.g., emulator scripting).
