# Cavern combat

Use `python tools/stress.py --tier dungeon --play` with VICE 3.8.
[Controls](controls.md) lists the inputs, costs, damage and cooldowns.
The ACME entry point is `src/DaemonC64.asm` with the interactive WALK flag.
The PRG opens on the [title screen](release-0.06.md). Press Return to start at the town counter. Combat waits for your first successful step after arriving on any floor or returning from town.

## Level and encounters

![The knight fires Nova near the entrance stairs and a green dragon.](images/cave-gameplay.png)
The blue segments below the six skills track [experience](equipment.md#leveling-up).

One PRG holds [15 generated floors and a final arena](depths.md).
Each generated floor has 255 monsters and a distinct combination of three
tactics. Floor 16 has twelve guards and a stationary 4x4 red demon.
Defeating the demon ends the game immediately.
The table below describes the first floor. Each floor after the first adds
1, 2 or 3 HP by size, including the guards on floor 16. Daemon has [three 160 HP phases](depths.md#floor-16).
From floors 4 through 15, eight [elites](depths.md#elite-monsters) have twice their
normal health and one of four special abilities.
See the [balance review](balance.md) for the damage progression.

The game builds the 64 by 64 tile level (128 by 128 character cells)
on the 6510. `generate.asm` seeds a 16-bit shift register from input timing
and CIA timers on first descent. It carves a core around each of
144 centers and connects every new site to its west or north neighbor.
Random extra passages add loops. Doorways from two to eight cells wide
produce both narrow passages and joined rooms.
This is a different layout from the fixed [scripted tour](full-dungeon.md).

![The GENERATING ... progress line above a black playfield, with the HUD still visible](images/carve.png)

During generation the raster interrupt keeps the middle split in the black
mode normally used between bands. The game restores character mode
only after drawing all 18 rows with the new font and colors. The top
line, mouse, HUD and music keep running.

Generation runs in phases. Clear old world and actor state, carve two
sites per frame, convert the wall mask one row at a time, then populate
the rooms. This keeps the raster and SID active while building. The entry
and exit occupy 2x2 patches from (2,2) to (3,3) and (121,121) to (122,122). The starting area is predictable,
while passage choices, loot and initial movement directions vary.
The 147 initial drops include one roll in each of the other 143 sites,
two coins near the knight and both potions. The assembly game ignores
the canned world used for building and testing the older artwork.
The lowest shaded row of a thick wall is walkable trim. Actors cover and
restore it on each step, and missiles pass over it. One-cell partitions
stay solid. Both maps use the resulting collision boundary.

The figures below describe the opening floor on Normal. A hit flashes
the knight red and briefly shows the damage on the left. Fan and Nova
use fiery sparks. Cross and Frost use stars. Bolt and Twin keep arrows.
[Support spells](controls.md#powers) use the Nova and Cross timers.

| Monster | Count | Size | HP | Behavior |
| --- | ---: | --- | ---: | --- |
| Goblin | 167 | 1x1 | 4 | Closes on the knight and tries a side step if blocked. Melee does 1 damage. |
| Skeleton | 64 | 2x2 | 10 | Shoots, waits, then advances twice. Slow melee and bullets each do 2 damage. |
| Dragon | 24 | 3x3 | 24 | Uses a slow yellow fireball beyond 5 cells for 4 damage, three fire rays at 2 to 5 cells for 3 each, or a pair of 5-damage blows in melee. |

A sweeping noise announces dragon breath. The three rays leave a fan
of orange flames on bare floor. Each cell burns for 128 active ticks
(about 2.1 seconds NTSC or 2.6 seconds PAL) and deals 4 fire damage
before defenses. The game lights at most one cell per tick. Each ray
stops at walls and leaves existing loot alone.

![Dragon breath leaving a trail of burning cells toward the knight](images/dragon-fire.png)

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
get stuck at obstacles. Click-to-walk uses local steering too.

The player has 12 ticks of protection after a hit. A monster flashes red
for eight active ticks before resuming or dying. Death restores all covered
ground before placing loot. An ordinary monster rolls gold 50% of the time,
equipment 27%, and a health potion up to 10%, depending on monster size
and the player's belt. An occupied drop area can prevent placement.
Gold shows a half-second notice with the actual amount. See
[equipment and treasure](equipment.md) for damage types and item stats.

## Town, inventory and settings

The shop is a paused trading screen. Entering it leaves the live dungeon
in RAM, including enemies, loot, discovery and missiles. It sells the ten
equipment types, two potions and town scrolls. The two ring positions accept the same
class of item. The 24-bit unsigned wallet saturates at 16,777,215 gold.
The counter quotes [buy and sale prices](equipment.md#item-levels-and-prices)
from item type, rarity and level. Stock changes when the floor changes. Shift-click sells immediately. Press C to
replace the counter with the character sheet while keeping the bag open.
Both views allow skill inspection and selection.

A [scroll](controls.md#town-scrolls) opens a cyan gate on a free 2x2 patch.
Monsters cannot hide it. Stepping onto any part suspends the dungeon
without a copy. Returning clears all four cells, including the ones
beneath the knight, and draws a shrinking swirl. The knight stays
in place, and combat clocks resume on the next step.

The XP bar sits below the skills. Defeating enemies earns
[permanent stat increases](equipment.md#leveling-up). The level-up
panel edits a temporary copy of the base attributes.

See [content budget](capacity.md) for resident expansion and disk options.

The game keeps the selected item in its original slot until both ends of
a trade or swap are valid. Drops test the whole footprint. A large item
temporarily covered by a monster stays put until all quarters can be
recovered. All four cells of a 2x2 drop use the item's rarity color.
A partially hidden item keeps its correct outline and color on the
exposed side.
Hover over the drop to see its resale value. Both potion counts sit one
row up beside their bulbs. The floor label occupies the last character
column. Neither the counts nor the label share minimap border colors.

Esc opens a list of actions. In town and the dungeon, **SAVE GAME** and
**LOAD GAME** each ask for confirmation. At the title, F5 loads directly.
The title reuses the settings controls and stores the screen in unused
dungeon RAM until the user closes the menu. **EXIT VICE** asks before
writing zero to `$d7ff`. The launchers enable `-debugcart` so VICE 3.8
handles the request. In a manual VICE session without that option the
game offers the **Alt+Q** shortcut. Master volume ranges from 0 to 11. Music
can be muted separately from combat effects. With smooth scrolling off,
the game prepares the destination and publishes only the last camera
position. Restart keeps these preferences but clears the run and returns
to town. The next descent creates a fresh dungeon.

## Music

The title and shop share a single pulse voice. Returning to town
restarts that theme. Opening the equipment sheet leaves it playing.

Floors 1 through 15 draw from a shuffled group of three tracks, with
no consecutive repeats. If you stay on one floor, the track plays for
about 111 seconds on NTSC or 112 seconds on PAL. The next track starts
after a ten-second rest.

| Dungeon track | Lead | Bass |
| --- | --- | --- |
| Original | Pulse, two octaves lower than the original recording | Triangle |
| The Bell Tower | Triangle with a quick attack and a ringing tail | Quiet narrow pulse |
| Ember March | Sawtooth with a slower, brass-like attack | Short square-wave pulses |

The [instrument settings](../src/engine/music.asm) control how each
note starts and fades. [Instrument selection](../src/engine/instruments.asm)
runs once per track change, including the return to town.

**Floor 16** plays **Daemon Battle**, a 24-second loop at about 160 BPM.
The lead on SID voice 1 plays one octave lower than the original
recording. It holds notes across kick, snare and hi-hat fills on
voice 2. Voice 3 stays available for combat effects.
Returning to town restores the shop theme. Re-entering the arena
restarts the battle music, including after defeat.

**Victory** switches to a slower 16-second melody on voice 1. It plays
once, releases the last note and stays silent until you start a new game.

The [finale data](../src/art/finale.siddata) combines transcriptions of
original Sound recordings. The [lead routine](../src/engine/solo.asm)
reads 71 bytes. The low four bits select pitch slots 1 through 16
by adding one to the stored value. The high four bits count extra
steps to hold that note. The [drum routine](../src/engine/battle.asm)
reads the next 64 bytes, four events per byte, for 145 hits across
256 steps. A zero lets the previous hit decay.

The next 32 bytes index victory pitches at half-second intervals.
A value of `$ff` extends the previous note. Two 30-byte tuning tables
follow, one for NTSC and one for PAL. Each build combines the seven
town pitches with the 15 pitches from the matching table.

## Frame scheduling and memory

- `anchors.asm` runs input, the HUD, movement, combat and a final dirty-cell
  flush. Each queued cell holds the final glyph and ink. During the bottom
  border the CPU copies both without decoding the tile again. The knight
  can move every eight active frames, or four with Stride. Pans freeze
  combat and preserve shots. The tight copy loop samples the mouse and
  buffers Q/E. Hold movement or fire through the pan to resume.
  The keyboard scanner checks that the shared PB4 line is released
  outside the selected column and requires two successive samples for
  M, C and Space. A press
  that starts on the belt cannot turn into a shot by dragging.
- `game.asm`, `combat.asm` and `enemies.asm` keep a list of actor IDs for
  each top row. The impact tile gives its vertical offset in a shape.
  This identifies the owner without another 16 KB occupancy plane.
  The game services one monster impact per tick and retries simultaneous
  contacts. The scheduler attempts up to eight monster turns, yielding
  early based on the CIA timer and pending screen updates. Frost
  lowers the limit to four for a second. Cross protects the knight for
  half a second. Both still fire their normal volleys.
- The shared 16-shot pool alternates two groups of eight. Seven effect
  sprites rotate through visible shots. Sprite zero is the crosshair.
  Players fire directional arrows. Enemies use round bullets, small
  flames and a larger fireball for Daemon's attack.
  Each missile normally updates every other tick at 1/256-cell precision.
  The CIA timer can defer a cast or the rest of a missile group when a
  busy frame needs the remaining time to publish the playfield. The
  starting slot rotates. Movement and expired hit flashes run first. Bolt,
  Twin and Nova have 36 updates and the other player shots have 32.
  A straight Bolt travels up to 15.75 cells. Formations wait for enough
  slots. Holding fire retries without spending mana on rejected casts.
- `walk-hud.asm` changes one bitmap row per bulb per tick. Color bands
  move up the liquid. A cast updates its slot immediately and the regular
  pass checks one of the six cooldown bars per tick. A ready button
  with the correct color skips the redraw. The high-resolution
  HUD reuses sprites 6 and 7 for the yellow diamond and cyan viewport below
  the playfield. `music.asm` reserves SID voice 3 for effects.
  Player damage takes priority over monster hits and shots.
  The title loop clocks the SID before the normal frame loop starts.
  Each [track on floors 1 through 15](#music) plays a 128-step phrase four times,
  fading in at the start and out at the end.
  Effects temporarily restore the shared SID master volume. The main
  loop services the music once per video frame, including in the shop,
  the map and camera transitions. Regular dungeon steps last 13 NTSC or
  11 PAL frames. The arena uses five or six NTSC frames and four or five
  PAL frames per step. Each group of 16 steps lasts about 1.5 seconds.
- `explore.asm` keeps 32 by 32 terrain and discovery masks at $7e00 and
  $7e80. A map sample covers four by four cells. [Atlas](../src/engine/atlas.asm)
  scans two live world rows per tick for the two impassable wall codes.
  It builds the map in the idle camera strip at $6000. Scanning takes
  64 ticks. The masked display takes another 18 ticks to open and
  18 to close. The next pan rebuilds its strip from the world.
- [View tables](../src/engine/view.asm) turn a row and column into one
  of 144 view IDs. [Floor history](../src/engine/history.asm) holds the
  kill, discovery and pickup bits in RAM behind I/O. The active world
  still occupies $8000-$bfff, replacing title art on first descent.
- A confirmed menu save or load suspends the raster loop.
  [Disk access](../src/engine/save-game.asm) uses $6000-$67ff for the ROM
  workspace backup and a complete record. The menu and title F5 share
  a [bounded reader](../src/engine/load-game.asm). After hardware setup,
  [validation](../src/engine/validate-save.asm) reuses the first page of
  the initialization code. A valid load rebuilds the shop and restores
  the campaign. An invalid load keeps the active world and character.
  Disk transfers are outside play timing.
- Code under I/O at $d000 runs with RAM selected. The IRQ restores hardware
  access temporarily. The timer sampler lives outside the bank it switches.

## Hardware scrolling

The camera still travels four pixels per frame. The VIC-II moves the
playfield using $d016 horizontally and the three low bits of $d011
vertically. Every packed cell uses the same character as a stationary
redraw. A goblin below a wall and a goblin below a dragon both use the
same goblin drawing. Each keeps its own color.

The top status line occupies raster lines 51 through 58. Lines 59 through
66 are a blank gap. The generation progress bar shares the status line.
The first playfield characters now occupy matrix row 1. In
aligned frames the VIC-II fetches this row at line 67. For a half-step
it fetches at 63 and the raster handler blanks the first four lines.
This exposes the lower four pixels of the outgoing row at the top and
the upper four pixels of row 19 at the bottom. The bitmap HUD always
starts on line 211, fetching from its own matrix at $42f8 and bitmap
at $77c0. The playfield remains 32 by 18 visible cells.

The [playable copy routine](../src/engine/pan-copy.asm) divides 18 rows
into three pairs followed by four triples. Each loop copies columns
10, 21 and 32, then 9, 20 and 31, continuing down to 0, 11 and 22.
The short first bands let the VIC fetch each old row before the CPU
writes the next view. The extra column covers horizontal half steps.
Preparation resolves each world row into separate character and color
rows. This lets a sword of any rarity use the same four glyphs. A full
copy reads both planes directly. The two loads take the same number of
cycles as the previous character load and indexed palette lookup.

On horizontal pans the first step always copies the screen. Subsequent
steps compare the current and previous strip offsets. When the 33 columns
match, only fine X changes and the game skips 594 character writes and
594 color writes. A direct jump still copies the entire destination.

The main loop patches the source addresses during preparation and on
the lighter vertical frames. Each full copy sets X to the horizontal
offset plus ten and Y to ten at the start of each band. Both count
down, which lets the source move while the destination stays fixed.
This removes 108 operand writes from each full copy. The
[row tables](../src/engine/pan-rows.asm) keep each indexed read inside
one page. The scripted anchor and dungeon tours retain their original
copy code.

During a vertical pan, every second frame needs a full 18-row copy. On the other
frames the camera can prepare the extra bottom row. On an upward step,
the code patches the next copy while the VIC finishes fetching the old
bottom row. It waits until line 212 before overwriting that row. The seven projectile slots update during the blank header interval.
Turning smooth scrolling off still publishes the aligned destination
directly. The [memory budget](capacity.md) lists the free pages and glyphs.

The header uses the same alphabet as the playfield. Inspection borrows
the top one or two playfield rows. Dirty-cell updates skip covered rows.
Leaving the item repaints them from the world or open sheet. Restart and
equipment changes split stat calculation, liquid scales and panel repaint
across paused frames. Each row is composed in RAM before the final cells
and colors are written to the screen. With both panels visible, no
background row needs to be read.

## Reproduce the checks

Run `python tools/stress.py --tier dungeon --check-play --model both`.
The runner builds the same PRGs as `--play`, drives a private VICE binary
monitor and saves logs, screen captures and JSON in
`build/walk-check/<model>/`. The monitor checks two generated dungeons, shopping, restart, equipment,
free melee, click movement and camera jumps,
then stages small encounters in RAM to isolate behavior. It drives the
1351 counters and CIA buttons, checks cursor pixels across raster splits,
all six powers, cardinal aim assistance, overlapping shots, walls, trim,
the black playfield during generation, right-click melee and expiry on the strike tick,
range, capacity, regeneration, attack poses, fire trails, a complete score, track changes,
damage, gold, potions, enemy patterns, a crowded fight, both camera axes,
map discovery and restoration. A separate fixture mixes 55 terrain, actor
and supply IDs with 2x2 equipment at different levels and rarities.
It checks every visible playfield pixel in 156 frames per model,
including items clipped at either edge, both directions on each axis,
the longest 12-cell sweeps and direct jumps. At the eastern edge it
checks both partial bytes of the minimap against the visible world
cells. It also checks that the header and HUD stay fixed and that
every [measured memory gap](capacity.md) retains its guard bytes.
The automated run mutes host audio.
The [floor tour](depths.md#repeat-the-tour) checks each lead and drum
trigger over a full battle loop. It also verifies that the victory
melody stops at the last step.
The [balance trials](balance.md#full-health-trials-after-tuning) cover
the final fight and progression through the campaign at accelerated
emulator speed. Check sound balance and physical pointer feel in the
interactive build.

| VICE 3.8 | Measured frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 11,358 | 13,531 | 14,811 | 13.36% | 0 | 0 |
| PAL | 10,205 | 13,511 | 14,791 | 24.75% | 0 | 0 |

The same VICE 3.8 run with `--profile-work` recorded the timer result
at each frame checkpoint, including 32 warm-up frames. The table compares
`optimize2` with `optimize1` at `0d127bb`. The earlier `9d15c8c` build
peaked at 14,057 cycles on NTSC and 13,988 on PAL.

| Model | Samples | Mean before | Mean after | Reduction | Peak before | Peak after |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 11,390 | 3,118.1 | 2,934.6 | 5.88% | 13,696 | 13,531 |
| PAL | 10,237 | 3,286.4 | 3,081.9 | 6.22% | 13,626 | 13,511 |

The game still advances once per video frame. The combat scheduler can
fit more work before reaching its existing time limit, so the order of
attacks and XP awarded in a crowded encounter can vary between builds.
Peak readings can also vary slightly between runs.

The test fails on a missed frame, a late split or less than 10% reserve
after adding 1,280 cycles to peak measured work. These results cover the
listed scenarios. They cannot establish a bound for every possible input
and monster arrangement. The independent `--tier anchors` and
`--tier dungeon` scripted builds still match the saved NTSC and PAL binaries.
