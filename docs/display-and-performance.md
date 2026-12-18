# Display and performance design

Working direction agreed during the UI discussion on 2026-12-18. This describes intended behavior, not features already implemented. Continue in ACME assembly; defer C/CC65.

## Scope and priorities

- Single player, with no companions or party information panel.
- Keep player movement and the playfield updating once per video frame. Target approximately 60 Hz on NTSC and 50 Hz on PAL, synchronized to the raster display rather than the jiffy clock.
- Defer, stagger, or simplify UI work before sacrificing movement cadence.
- Begin with stationary rooms and room-to-room transitions. Smooth scrolling is a desired extension to validate early, not a guaranteed capability of the current prototype.
- Inventory, character sheets, shops, and other full interfaces are outside this initial screen design.

## Screen layout

| Region | Starting allocation | Intended content |
| --- | --- | --- |
| Top | 2 character rows / 16 pixels | Location, target information, and short messages; browse text history up/down. |
| Middle | 18 character rows / 144 pixels | Custom-character dungeon, actors, and effects. |
| Bottom | 5 character rows / 40 pixels | Health and mana orbs, six skills, status icons above the skills, and a compact mini-map if space permits. |

The user allows one or two top rows; two is the working allocation, keeping the viewport height stable. One would leave 19 playfield rows. Temporary information should appear only when useful, using left/right areas or overlays rather than permanent companion text.

The middle band spans the screen width. Optional black side margins can narrow the visible dungeon and conceal terrain entering or leaving the viewport. The first mockup should try 32 visible columns with four black columns on each side; the exact width remains provisional.

| Visible playfield | Nominal pixel area | Pixel-grid ratio |
| --- | --- | --- |
| 40 x 18 characters | 320 x 144 | Wide |
| 32 x 18 characters | 256 x 144 | About 16:9 |
| 24 x 18 characters | 192 x 144 | 4:3 |

These are pixel-grid ratios, not guaranteed physical display proportions on PAL/NTSC. Smaller margins also constrain the amount of text that fits there.

Black margins reduce rendering work only if concealed cells are skipped. Simulation cost needs separate limits on active objects. Black background alone does not hide foreground sprites; edge masking, clipping, or sprite disabling needs an explicit design.

## Graphics approach

- Top: readable character text, with independently managed message history.
- Middle: custom characters for reusable dungeon tiles; hardware sprites for the player, monsters, and selected effects.
- Bottom: bitmap artwork for curved orbs, skill icons, borders, and potentially the mini-map. Update changed portions rather than redraw the whole panel.
- Use raster interrupts for horizontal display-mode splits and restore scrolling settings so the HUD and top text remain fixed.
- A bitmap mini-map beside a character-mode dungeon on the same scanlines would require a substantially more complex vertical mode split. Prefer a mini-map in the bottom bitmap band, or a character-based side map. Final map location needs a space/readability mockup.
- Bitmap drawing still has C64 color and resolution constraints; it does not provide unrestricted per-pixel color.

## HUD behavior

- Six visible skill slots, a prompt selected-skill highlight, availability feedback, and cooldown indicators.
- Health and mana orbs with staged fill animation; provide prompt critical feedback even if decorative fills lag.
- Status icons above the powers, with clear appearance/expiration feedback.
- Compact target name/health and contextual top information.
- Mini-map updates on exploration or at a reduced rate; larger map presentation remains open.
- Five bottom rows are a tight budget. Orb size, six readable skills, status strip, and mini-map placement must be judged together before finalizing artwork.

Sprites are shared between actors and projectiles. Several dots may share one sprite when they form one coordinated effect; independently moving shots increase resource demand. Animated terrain characters may handle some effects. Actor/projectile limits and any multiplexing strategy remain to be measured.

## Frame budget

| Priority | Work | Scheduling direction |
| --- | --- | --- |
| Essential | Input, player movement, immediate collision, camera and sprite positioning | Every video frame. |
| Essential | Raster splits and required scrolling preparation | Meet fixed display deadlines. |
| Gameplay | Enemy decisions and pathfinding | Stagger decisions while keeping visible movement smooth. |
| Feedback | Health/mana changes, selected skill, critical status | Small prompt updates; decoration may follow. |
| Background | Orb animation, cooldown artwork, mini-map, text history | Update on change and spread work across frames. |

Use NTSC as the tighter CPU-time target and verify PAL separately, including consistent movement speed in real time. Display DMA and sprites reduce available CPU time below the nominal frame cycle count. Reserve headroom for later combat and audio work.

Hardware fine scrolling is inexpensive. Crossing an eight-pixel character boundary requires preparing shifted screen data and new rows/columns; color movement can be costly. Diagonal boundary crossings are an important worst case. A 32 x 18 viewport has 576 visible character cells, but buffer layout may require additional storage or work.

Prepare upcoming character buffers over multiple frames where possible, constrain camera speed to the preparation budget, and investigate terrain color choices that reduce color-copy costs. Swapping character screen buffers does not swap color RAM. Complete and validate both buffers before enabling page flips; the current prototype has a known incomplete-buffer issue.

## Milestones and acceptance

Use the [repeatable stress-test specification](stress-test.md) and [runner](running-stress-tests.md) as the regression gate. A separate block-out renderer and automated suite now implement the initial workload. Results cover those routines and assets; additional production features need to join the suite before their performance is covered.

Compile and run the stress harness as a separate PRG when needed to conserve memory in the playable build. Share the engine routines being measured; keep test-only scripts and reporting outside the production binary.

1. Make a screen mockup to assess the 2/18/5 split, margins, skill readability, orbs, status row, and map placement.
2. Establish stable raster splits and frame-synchronized movement in one stationary room. Fix the existing incomplete page flipping first.
3. Add room-to-room transitions and representative monsters, projectiles, input, and incremental HUD updates.
4. Build an early scrolling performance test with the same layout. Exercise horizontal, vertical, and diagonal scrolling, especially simultaneous character-boundary crossings.
5. Measure worst-case frames in VICE 3.8 at normal emulated C64 speed, with representative combat and UI work. Do not infer performance from host speed, warp mode, or an empty scene.

Acceptance target: no missed movement/display deadlines in the agreed stress scene, fixed top/bottom regions, no scroll tearing or stale buffers, and remaining time for planned gameplay. Define actor counts, camera speed, projectile counts, and a numeric cycle reserve before claiming a performance guarantee.

If the scrolling budget fails, reduce background work, effect complexity, or active-object counts before considering a lower movement rate. Room-to-room remains the first playable milestone and fallback.

## Open decisions

- Input scheme: the user mentioned both no keyboard and WASD with 1-6 skills, plus a mouse alternative. Clarification is pending; do not treat either scheme as approved. The likely mouse is the Commodore 1351 in proportional mode.
- The starting world map is 64 x 64 logical tiles, each 16 x 16 pixels. The 32 x 18-character viewport shows 16 x 9 tiles; a 32 x 32-pixel mini-map uses one pixel per 2 x 2 tiles. Final viewport width, terrain palette, scrolling speed, and camera-follow behavior remain open.
- Top message-history interaction and whether browsing pauses gameplay.
- Actor/projectile limits, sprite allocation, memory map, buffer/color strategy, and exact PAL/NTSC timing.

## Technical references

- [Raster interrupts and split screens](https://a.c64os.com/post/rasterinterruptsplitscreen)
- [C64 frame timing](https://www.c64-wiki.com/wiki/raster_time)
- [Smooth scrolling and color RAM considerations](https://1amstudios.com/articles/c64-smooth-scrolling/)
- [Commodore 1351 mouse documentation](https://retroisle.com/commodore/c64128/OriginalDocs/1351mousev11.php)
