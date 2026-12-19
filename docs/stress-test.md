# Repeatable frame-budget stress test

Status: the separate block-out PRG and automated runner are implemented. See [running the stress tests](running-stress-tests.md) for commands and scope. The suite exercises the initial display workload; future production features and the long acceptance profile require their own results before making a broader frame-rate commitment.

The current branch also contains the [character-creature track](character-creatures.md): native video/effect updates, eight-pixel actor steps, persistent ground items under creatures, and fair frame-cycled effects. It has separate configuration-specific baselines. The earlier hybrid crowd approach is archived on `experiment/hybrid-crowd` at `71b9211`.

The next track adds [mixed creature footprints and smooth scrolling](sized-creatures-and-scrolling.md) with `--tier sized`. The approved one-cell demo is preserved on `checkpoint/character-grid-demo`; the original default and character-tier PRGs remain byte-identical to their earlier baselines.

## Purpose

Keep a deterministic stress scene that can be rerun after changes to rendering, gameplay, UI, assets, or audio. It must use the same engine routines as the playable build, with scripted inputs replacing human input. A separate simplified renderer would not protect the game from regressions.

The acceptance target is one input/movement/display update per video frame: approximately 60 Hz NTSC, 50 Hz PAL. A performance claim applies to the tested machine model, build, and supported workload limits. Testing alone cannot guarantee arbitrary future scenes or unlimited enemies; enforce the tested limits in the game.

## Reproducible setup

- ACME assembly, compiled and run as a separate benchmark PRG to respect the C64's limited memory. The playable PRG need not contain test scripts, scenarios, counters, or reporting machinery.
- Share the production engine routines through assembly includes/modules or conditional assembly. Keep benchmark-only data and code outside the playable build. The benchmark must still fit stock C64 memory and reproduce relevant production memory placement, assets, and runtime costs; report any differences rather than assuming the separate build is equivalent.
- GTK3 VICE 3.8 C64SC with an explicit machine model, stock CPU speed, and warp disabled during measurement. Preserve the user's normal emulator settings by using benchmark-specific configuration/options.
- NTSC is the initial performance gate; run the same suite separately on PAL. Test other machine revisions before claiming support for their timing.
- Fixed map, random seed, initial positions, input script, and frame counts. Drive actions at the game input boundary so future joystick/keyboard/mouse choices do not change the scene.
- Record the exact commit plus whether the tree is dirty, PRG hash, assembler and VICE versions, machine model, scenario version, workload limits, and instrumentation mode with every result.
- Keep source scenarios, scripts, and accepted baseline summaries under version control. Put generated PRGs, logs, and detailed reports under `build/stress/`.
- The runner builds, launches, executes all eight block-out scenarios, collects counters/screenshots, compares matching accepted quick baselines, and exits nonzero on failure. Run `python tools/stress.py --model both`; see the runner guide for full acceptance and deliberate-failure commands.

## Workload envelope

Start with the 2/18/5 screen layout and provisional 32 x 18 visible dungeon. The agreed world is 64 x 64 tiles of 16 x 16 pixels, with a 32 x 32-pixel mini-map representing 2 x 2 tiles per pixel. Test actual color data, fixed top text, bitmap HUD, side masking, and active sprites together. Synthetic art is acceptable initially, but costs must be rechecked when real assets arrive.

Proposed first workload, subject to implementation measurements: one player, four enemies, and three independent projectile sprites (eight hardware sprites total). Include same-scanline overlap to expose peak DMA and priority effects. This is a test proposal, not an agreed final enemy limit. Larger logical populations and sprite multiplexing require an additional measured tier before becoming supported features.

Use a camera-speed matrix of one and two pixels per frame as initial test cases. Run maximum supported speed and every scroll phase, including simultaneous horizontal/vertical character-boundary crossings. Declare the final supported speed after measurement; do not silently reduce it to pass.

## Scenario suite

| Scenario | Required load and checks |
| --- | --- |
| Stationary room | Player movement and collisions, all display bands, representative actor animation, and HUD updates. Establish base cost. |
| Room transitions | Repeated exits/entries in every supported direction. Define transition loading separately from active play; movement must not hitch during active frames. Record transition duration rather than hide it in averages. |
| Horizontal scrolling | Both directions; continuous boundary crossings, new terrain columns, colors, edge concealment, and direction reversals. |
| Vertical scrolling | Both directions; continuous boundary crossings, row preparation, colors, and fixed HUD/top boundaries. |
| Diagonal scrolling | All four diagonals; arrange simultaneous row/column changes and direction reversals at boundaries. |
| Combat peak | Maximum supported actors/projectiles, collisions, damage, spawning/despawning, animation, and deliberately clustered sprite positions. |
| Combined worst case | Diagonal boundary crossing plus combat peak, simultaneous HUD dirties, mini-map exploration, top messages, and production audio once available. |
| Sustained pressure | Keep UI changes arriving at their maximum supported rate while essential work stays busy. Verify bounded backlog, eventual updates, and no movement starvation. |

The suite grows with the game. Until scrolling, combat, or audio exists, its scenario is UNIMPLEMENTED, not PASS. Existing-only results are useful baselines but do not certify the complete design.

## Timing instrumentation

- Count elapsed video frames independently from completed movement/render frames. A single late-frame flag is insufficient if multiple frames are missed. Use counters large enough for the full run and handle wrap explicitly.
- Detect missed movement deadlines, late display splits, and incomplete scroll preparation. A high average frame rate does not excuse one missed mandatory deadline.
- Measure worst elapsed cycle time and minimum remaining budget, including interrupt time and VIC-II/sprite bus contention. A raster-line sample alone is too coarse for the final gate.
- Account for the full frame, including deferred UI and audio, and record individual deadline margins. Finishing before the next frame is insufficient if an earlier raster split was late.
- Border-color timing markers are useful diagnostics; counters and machine-readable reports provide the regression result.
- Keep instrumentation overhead known and consistent across comparisons. Ensure the measured configuration represents production work; diagnostics must not disable expensive features to pass.
- Include a watchdog outside the emulated program: a crash, jam, hang, missing report, or incomplete run is a failure, never a zero-miss pass.

## Initial pass/fail proposal

For each implemented scenario and machine model:

1. Warm up for 300 video frames, then measure at least 18,000 frames. This is about five minutes on NTSC and six on PAL; use actual frame counts in the report.
2. Complete exactly one scheduled movement/display update per active video frame, with zero missed mandatory deadlines and zero incomplete buffer swaps.
3. Keep at least 10% of the nominal frame period as measured worst-case spare time after scheduled work, while meeting every earlier raster deadline. This is an initial reserve target to validate, not spare time already demonstrated. Report cycles and percentage for the selected model.
4. Verify deterministic checkpoints for player/world state and scroll state, so skipping simulation or freezing the camera cannot make a test pass.
5. Preserve the fixed top/HUD and correct scrolling colors, sprite edges, and complete buffers. Use reference screenshots at scripted checkpoints plus visual review initially; timing counters alone cannot certify rendering correctness.
6. Keep UI backlog bounded. Define per-feedback latency limits before enabling that scenario; allow decorative animation to lag, but require prompt selection/damage/status feedback. Sustained overload should coalesce obsolete decorative updates rather than grow an unbounded queue.

A fast development run can shorten duration for debugging, but cannot replace the full acceptance run. Preserve the first failing frame and its seed/phase/counters to make regressions reproducible.

## Regression policy

- Run the full suite before accepting changes to frame-critical routines, display layout, sprite allocation, scroll speed, workload limits, or significant assets. Include new production features in the suite before claiming their performance is covered.
- Compare worst-case cost and deadline margins against a checked-in baseline. Report cost increases even when the hard gate still passes.
- Never update the baseline automatically to conceal a failure. Explain a baseline change and retain the old result for comparison.
- Add an overload diagnostic above supported limits to exercise graceful rejection/deferred work. Report it separately from supported-load acceptance.
- Room-to-room remains a valid first playable mode. A scrolling failure must remain visible until resolved or scrolling is explicitly removed from the supported scope.

## Implementation checklist

- [x] Define a first test tier: eight sprites, one/two-pixel camera steps, eight-frame decorative UI service limit, and a 10% reserve gate. These remain block-out limits pending final gameplay design.
- [x] Establish complete back buffers, frame synchronization, and text/character/bitmap splits in the new block-out engine. The legacy assembly target remains separate.
- [x] Add reusable engine instrumentation and deterministic scripted input.
- [x] Implement the separate benchmark target and external runner/reporting.
- [x] Save initial quick NTSC/PAL baselines after validation, including screenshot boundary checks and five deliberate-failure controls. See `tests/baselines/`.
- [ ] Run the long profile separately before calling long acceptance complete.
- [x] Add block-out room jumps, all scrolling directions, and an eight-sprite combat load. Replace simplified probes/room jumps with production behavior as it arrives.
- [x] Add combined load, sustained UI pressure, and screenshot/memory checkpoints.
- [x] Document the one-command runner and baseline comparison workflow.
- [ ] Extend coverage to final art, richer terrain colors, real AI/combat, audio, loading, and final input handling.

Timing background: [C64 frame timing](https://www.c64-wiki.com/wiki/raster_time) and [scrolling/color RAM behavior](https://1amstudios.com/articles/c64-smooth-scrolling/).
