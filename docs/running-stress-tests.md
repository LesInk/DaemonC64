# Running the block-out benchmark

The playable game and scripted benchmarks share the ACME entry point
[`src/DaemonC64.asm`](../src/DaemonC64.asm). The runner generates the required
artwork and assembles a separate PRG for each target. The default
block-out benchmark measures a fixed workload with placeholder art.
Use the [gameplay checks](cavern-combat.md) to measure the playable build.
The [release checks](release-0.05.md) separate these results from the
scripted tests. Run builds in sequence because they share generated assets.

Run `python tools/check_saves.py` for drive 8 on both standards. The
script makes a fresh folder under `build/` for each run. It writes a
Nightmare save, replaces a corrupted copy, restores the character in
another session and travels between floors. It also tries a damaged file,
a truncated file and an empty drive, then starts a Casual run. Tests check
monster health, a 24-bit wallet, difficulty, ground loot and the penalty
for defeat. After each write the test compares the aiming code in RAM
with its pre-save bytes, resumes play and checks that a Bolt appears.
The menu checks cancel with both the mouse and Esc, then confirm a
load after the first floor has replaced the title in RAM. On rejection,
the tests compare the live character, gear, dungeon and floor history.
They also verify the status text. The test never mounts the player's
save directory.

Use `--tier characters` for the [character movement and persistent-loot experiment](character-creatures.md). Its video loop runs natively, actors step in 8-pixel cells, and sprite effects rotate between frames. The default tier below remains the original scrolling test.

For mixed footprints and per-pixel camera movement, use `--tier sized`; see [sized creatures and smooth scrolling](sized-creatures-and-scrolling.md). The approved single-cell demo remains on `checkpoint/character-grid-demo`.

For actual multi-tile silhouettes and per-instance colors, add `--composite-art` to the sized tier: `python tools/stress.py --tier sized --composite-art --model both --visible`. Its smaller initial population and slower decorative UI service are documented in [composite artwork](composite-art.md).

For the [camera-anchor tour](camera-anchors.md), use `python tools/stress.py --tier anchors --model both`. This separate profile runs one 1,000-frame tour after 32 warmup frames. It checks 100 persistent monsters, 32 logical projectiles and four paused diagonal transitions. Use `--effects 16` for a shorter sprite rotation. The general eight-scenario timing below applies to the earlier tiers.

For the [full dungeon](full-dungeon.md), use `python tools/stress.py --tier dungeon --model both`. The standard profile visits 144 camera positions across all 57 rooms. Use `--frames 350` to sample the start of the route, or `--visible` to watch the tour. Run `python tools/dungeon_map.py` for the numbered room plan and the level diagram.

## Requirements and commands

Use Python 3 (standard library only), ACME 0.97, and GTK3 VICE 3.8 C64SC. The runner has defaults for this workstation's installed assembler/emulator; pass `--acme PATH --vice PATH` elsewhere. Run from the project root. VICE needs a desktop-capable process outside the restricted sandbox on this workstation.

Quick regression suite, both video standards:

```powershell
python tools/stress.py --model both
```

This runs eight scenarios, each with 120 warmup and 600 measured frames. Allow roughly four minutes plus startup for both models. Add `--visible` to watch the block-out. Inputs are scripted, so moving controls does not change the scenario. Each run closes only the emulator process it started.

Long acceptance suite:

```powershell
python tools/stress.py --model both --full
```

This runs 300 warmup and 18,000 measured frames per scenario. Allow approximately 41 minutes for NTSC and 49 minutes for PAL, plus startup/checkpoints. The quick suite is an initial regression baseline, not a substitute for this longer run.

Build without launching:

```powershell
python tools/stress.py --build-only
```

Use `--frames N --warmup N` for debugging. These shorter runs do not establish full acceptance. Results and the PRG are written under a timestamped `build/stress/` directory, or a directory specified by `--output`.

## What the block-out exercises

- A fixed two-row text header, 18-row character dungeon, and five-row bitmap HUD.
- A 32-column dungeon with black side margins, two terrain patterns, and a 64 x 64 map of 16 x 16-pixel tiles.
- A 32 x 32-pixel mini-map at one pixel per 2 x 2 logical tiles, with a periodically serviced view-center marker. The whole map is visible in this block-out; exploration/fog is future work.
- Two orb placeholders, six numbered skills with a changing selection highlight, six status placeholders, and gradual bitmap updates. Labels describe slots, not a settled physical control mapping.
- One player placeholder, four enemy placeholders, and three arrow placeholders. Eight sprites are active, clustered on the same scanlines in combat cases. Shared actor movement and terrain probes provide load; this is not final combat or pathfinding.
- Room jumps, horizontal/vertical/diagonal camera motion, reversals, one/two-pixel-per-frame speeds, continuous rendering, and simultaneous HUD pressure.
- A tiny SID tone/register update. No production music driver is included yet.

The renderer deliberately redraws all 576 visible character cells into the back buffer each update, then publishes the complete buffer. It also prepares the matching glyphs off screen. Horizontal fine scrolling uses VIC-II registers; vertical fine motion uses precomputed character-pair glyphs. Keeping vertical hardware scroll fixed avoids moving the HUD's badlines. This four-glyph approach depends on the current two terrain patterns: richer art needs a fresh performance/memory assessment.

The map uses 4 KB of logical tiles and a 16 KB expanded character-pair cache. VIC assets/buffers occupy bank `$4000-$7fff`; code and benchmark records are below that. The HUD uses only the last 40 bitmap lines, allowing unused bitmap space to hold its static backup. This fits stock C64 RAM but is a prototype allocation, not the final game's memory budget. No REU or accelerated CPU is required.

## Automated gate and artifacts

The checks below describe the original tier. The sized tier adds full footprint/layer checks, all eight font phases, the bank-switch header scanline, and all 144 playfield scanlines outside sprite bounds; it retains the frame/deadline/headroom gates. See its design document for the revised memory layout.

The runner checks every scenario for:

- Exactly the requested number of elapsed and completed movement frames, zero missed deadlines, and no late raster splits.
- Measured frame periods consistent with the chosen PAL/NTSC model, plus VICE warp disabled and speed set to 100%.
- Worst measured work plus a conservative 1,024-cycle allowance staying below 90% of the video-frame period. The allowance covers the initiating IRQ and bookkeeping outside the timed region; it is included in reported reserve.
- Expected scripted camera coordinates/checksum, render count, HUD progress, and no UI item waiting more than eight update frames.
- Expected map cells and vertical glyph phase in the completed back buffer, selected-skill colors, mini-map marker, and intact memory guards.
- Fixed header pixels and the first eight displayed playfield scanlines at each checkpoint, including horizontal fine-scroll alignment. This catches the one-scanline seam caused by writing the scroll register after a badline fetch.
- Eight ordered scenario checkpoints and a final completion marker. A crash, hang, disconnected monitor, timeout, or malformed/incomplete report fails the run.

Two cascaded CIA timers measure elapsed cycles, including DMA and interrupts. Long work intervals saturate the reported cost instead of wrapping into a false pass. Diagnostic overhead remains enabled in the benchmark. A second timer sample tracks video-frame intervals independently of completed engine updates. The runner verifies the speed/initial-warp/autostart-warp settings and rejects implausibly fast wall-clock completion; VICE 3.8 does not expose its live warp state as a `WarpMode` resource.

Each model directory contains `results.json`, assembler report/labels, VICE logs, the PRG, and a PNG captured at each scenario checkpoint. Screenshots show the last displayed frame; the memory checks inspect the just-completed back buffer. Human review is still needed for visual quality and transient artifacts between checkpoints. These checks do not constitute automated pixel-perfect verification of every displayed frame.

Exit code **0** means the implemented workload passed; **1** means a timing, state, configuration, or execution failure. Read `results.json` for details. An internal emulated-frame timing pass does not establish that a slow host physically displayed every frame.

## Regression baselines

For standard quick runs, the runner automatically compares matching accepted files in `tests/baselines/`. It reports worst-cycle changes and rejects unexpected deterministic state/view changes. The hard 10% headroom gate applies independently of the baseline.

Use `--baseline PATH` to compare another matching single-model result. Use `--no-baseline` only when investigating or preparing an intentional baseline change. Never automatically replace an accepted baseline: review the workload, state changes, screenshots, and timing first. A quick baseline does not imply a long acceptance run has passed.

## Verify that failure detection works

These commands must return nonzero. They are deliberately failing diagnostics, not normal acceptance runs:

```powershell
python tools/stress.py --overload --frames 16 --warmup 8
python tools/stress.py --long-stall --frames 4 --warmup 4
python tools/stress.py --watchdog-seconds 1 --frames 600 --warmup 120
```

The first injects enough work to miss video frames. The second exceeds a 16-bit timer period and must report saturated cost (`65535`), as well as missed frames. The third verifies that an incomplete run cannot pass. Generated failing reports are retained for inspection.

Automate all failure-control checks with:

```powershell
python tools/check_stress_harness.py
```

This command expects the child benchmarks to fail and returns **0** only when overload, long-stall timer saturation, watchdog timeout, a deliberately reintroduced scroll seam, deleted ground treasure, starved sprite effects, and an incompatible baseline are all correctly rejected. Its summary and individual failing reports are saved under `build/stress/`.

## Remaining coverage

Extend this suite as real gameplay replaces placeholders. Current timing results do not cover richer terrain/color scrolling, sprite multiplexing, arbitrary object counts, final collision/pathfinding, disk loading during transitions, production audio, fog of war, or the unsettled input scheme. PAL and NTSC currently run the same per-frame workload; real-time gameplay speed normalization remains a production requirement.

The full design and staged acceptance policy remain in [stress-test.md](stress-test.md).
