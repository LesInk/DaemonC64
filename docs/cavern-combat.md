# Cavern combat

Use `python tools/stress.py --tier dungeon --play` with VICE 3.8.
[Controls](controls.md) lists the inputs, costs, damage and cooldowns.
The ACME entry point is `src/stress.asm` with the interactive WALK flag.
The PRG runs indefinitely. Monsters wait for the first movement or cast.

## Level and encounters

The 64 by 64 tile level spans 128 by 128 character cells. It keeps the 57
mixed-size rooms and 144 camera centers of the [scripted dungeon](full-dungeon.md).
There are 29 two-cell, 28 three-cell and 52 four-cell passages. Generation
checks clearance along each passage and reachability for the knight.
Rock caps and shaded front faces use a repeatable random seed.
The lowest shaded row of a thick wall is walkable trim. Actors cover and
restore it on each step, and missiles pass over it. One-cell partitions
stay solid. Both maps use the resulting collision boundary.

| Monster | Count | Size | HP | Behavior |
| --- | ---: | --- | ---: | --- |
| Goblin | 167 | 1x1 | 4 | Closes on the knight and tries a side step if blocked. Melee does 1 damage. |
| Skeleton | 64 | 2x2 | 10 | Shoots, waits, then advances twice. Slow melee and arrows each do 2 damage. |
| Dragon | 24 | 3x3 | 24 | Uses a slow yellow fireball beyond 5 cells for 4 damage, three fire rays at 2 to 5 cells for 3 each, or a pair of 5-damage blows in melee. |

Goblins lunge, skeletons raise a weapon or draw a bow, and dragons show
claws or a flame. The stationary font reserves its last 16 characters for
these poses. The dirty-cell queue selects the alternate glyphs without
modifying the world tiles. A pose lasts up to 16 active ticks. Damage
flashes, movement and full redraws take precedence. The scheduler ends
a batch after an attack to bound the number of pose changes per frame.

Range uses the larger of the two edge separations, so diagonal contact
counts. Projectiles keep their launch vector. Move across the line of fire
to dodge. Melee and movement use scheduled monster turns. Every enemy
keeps its identity, HP, position, attack phase and covered ground offscreen.
Far enemies wander on alternate passes. The AI does local steering and can
get stuck at obstacles. Right-click movement also uses local steering.

The player has 12 ticks of protection after a hit. A monster flashes red
for eight active ticks before resuming or dying. Death restores all covered
ground. A coin goes on an empty square in the footprint, then on a free
neighbor if necessary. If both are completely occupied the player gets
the coin directly. Picking up gold shows `+1 GOLD` for 30 NTSC or 25 PAL
ticks. A hover label otherwise persists until the target changes.

The initial 146 drops include 36 each of gold, swords and shields, plus
19 bottles of each kind. The permanent stairs are at cells (3,3) and
(122,122). Actors can temporarily cover stairs or items. Full potion
stacks leave bottles intact. Equipment and changing levels are future work.

## Frame scheduling and memory

- `anchors.asm` runs input, the HUD, movement, combat and a final dirty-cell
  flush. The knight moves at most once per eight active frames. Pans freeze
  combat and preserve shots. The tight copy loop samples the mouse and
  buffers Q/E. Hold movement or fire through the pan to resume.
  The keyboard scanner checks that the shared PB4 line is released
  outside the M column and requires two successive M samples. A press
  that starts on the belt cannot turn into a shot by dragging.
- `game.asm`, `combat.asm` and `enemies.asm` keep a list of actor IDs for
  each top row. The impact tile gives its vertical offset in a shape.
  This identifies the owner without another 16 KB occupancy plane.
  The game services one monster impact per tick and retries simultaneous
  contacts. The scheduler attempts up to eight monster turns, yielding
  early based on the CIA timer and pending screen updates.
- The shared 16-shot pool alternates two groups of eight. Seven effect
  sprites rotate through visible shots. Sprite zero is the crosshair.
  Each missile updates every other tick at 1/256-cell precision. Bolt,
  Twin and Nova have 36 updates and the other player shots have 32.
  A straight Bolt travels up to 15.75 cells. Formations wait for enough
  slots. Holding fire retries without spending mana on rejected casts.
- `walk-hud.asm` changes one bitmap row per bulb per tick. Color bands
  move up the liquid. A cast updates its slot immediately and the regular
  pass refreshes one of the six cooldown bars per tick. The high-resolution
  HUD reuses sprites 6 and 7 for the yellow diamond and cyan viewport below
  the playfield. `music.asm` uses two SID voices for the score and a third
  for effects. Player damage takes priority over monster hits and shots.
  The four 32-step phrases last about 28 seconds. The music fades in and
  out with a ten-second rest before repeating. Effects temporarily restore
  the shared SID master volume. The score runs through camera preparation
  and scrolling. Opening the paused map silences all three voices.
- `explore.asm` keeps 32 by 32 terrain and discovery masks at $7800 and
  $7880. A map sample covers four by four cells. The generator also packs
  a one-bit-per-cell level plan into RAM under I/O at $d800. While paused,
  the map borrows the $5800 scrolling font and saves it in the camera's
  $c000 strip buffer. It restores the font on close. Each transition takes
  18 frames. The full level fits the 128 by 128 pixel view without scrolling.
- Code under I/O at $d000 runs with RAM selected. The IRQ restores hardware
  access temporarily. The timer sampler lives outside the bank it switches.

## Reproduce the checks

Run `python tools/stress.py --tier dungeon --check-play --model both`.
The runner builds the same PRGs as `--play`, drives a private VICE binary
monitor and saves logs, screen captures and JSON in
`build/walk-check/<model>/`. The monitor checks the initial dungeon,
then stages small encounters in RAM to isolate behavior. It drives the
1351 counters and CIA buttons, checks cursor pixels across raster splits,
all six powers, cardinal aim assistance, overlapping shots, walls, trim,
range, capacity, regeneration, attack poses, the complete music loop,
damage, gold, potions, enemy patterns, a crowded fight, both camera axes,
map discovery and restoration. The automated run mutes host audio.
Check sound balance and physical pointer feel in the interactive build.

| VICE 3.8 | Measured frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 3,706 | 13,964 | 15,244 | 10.83% | 0 | 0 |
| PAL | 3,340 | 13,958 | 15,238 | 22.48% | 0 | 0 |

The test fails on a missed frame, a late split or less than 10% reserve
after adding 1,280 cycles to peak measured work. These results cover the
listed scenarios. They cannot establish a bound for every possible input
and monster arrangement. The independent `--tier anchors` and
`--tier dungeon` scripted builds still match the saved NTSC and PAL binaries.
