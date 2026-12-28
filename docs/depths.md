# Dungeon floors

Walk onto the dark-blue 2x2 stairs to descend. Light-blue stairs go up
one floor and open the shop from floor 1. In town click **DESCEND** or
press **+**. Use `--dev` for free travel with the **+** and **-** keys.

- The **GENERATING ...** bar advances while the playfield stays black. The split
  interrupt restores the middle after all 18 screen rows are ready.
- Descending lands the knight near the entrance. Ascending lands the
  knight beside the previous floor's exit. Each arrival waits for a
  successful movement step, including when you return from town.
- **T** opens a [town portal](controls.md#town-scrolls) during play.
  The shop pauses the live floor. Descend to return to the portal.

The game holds one 128 by 128 grid in RAM. The seed reconstructs the
layout. On floors 1-15, slain monsters stay dead, explored views stay
visible on the map and collected room supplies stay gone. Survivors
return to their starting positions at full health. A new visit to the
arena resets the entire encounter.

The game remembers the last 28 equipment placements across ordinary floors.
Picking up a piece clears its record. On return, a blocked item can move
to a neighboring spot. If all four alternatives are blocked, the item
doesn't appear on that visit. Collect valuables before taking the stairs.
Loose coins and potions dropped by enemies, fires and shots disappear.
Your stats, XP, unspent points, equipment, bag, belt and gold travel with you.
[Saving and loading](controls.md#saving-and-loading) uses the same floor records.

## Try the first eight floors

Each row gives the room style and three species on that floor. All 255
creatures get scheduled turns, including those outside the camera.
On Normal, a small monster starts with 4 HP and gains 1 per floor after the first.
Medium monsters start with 10 and gain 2. Large ones start with 24 and
gain 3. On floor 15 these totals are 18, 38 and 66 HP. From floor 4
through 15, eight [elites](#elite-monsters) per floor have special
abilities and guaranteed gear rolls.
See the [damage table](balance.md#enemy-strength) for all four depth bands. Deeper floors also increase
the [odds of higher gear tiers](equipment.md#rarity-by-floor).

| Floor | Room style | 1x1 | 2x2 | 3x3 |
| --- | --- | --- | --- | --- |
| 01 | Cave, open chambers | Goblin pursues | Skeleton shoots, pauses, closes | Dragon throws fireballs or breathes a cone |
| 02 | Keep, square piers and wide doors | Bat zigzags | Warden fires from its post | Beholder shoots, circles and backs off at close range |
| 03 | Nest, rounded corners | Spider waits in ambush | Warlock fires a cone and retreats | Golem pauses before marching |
| 04 | Mine, narrow galleries | Imp charges to shooting range | Raider pursues | Chimera lines up a shot and advances |
| 05 | Tomb, recessed niches | Wisp shoots and circles | Specter zigzags | Hydra holds position and switches between fireballs and cones |
| 06 | Maze, narrow passages with few loops | Rat advances in bursts | Hunter shoots and keeps its distance | Crusher closes in and casts a cone |
| 07 | Hive, wide connected lobes | Wasp weaves in and shoots at close range | Shaman guards a lane with fire | Phoenix casts a cone and retreats |
| 08 | Rift, broad openings and narrow mouths | Leech matches your lane before rushing | Sentinel aligns its shot | Lich fires from a fixed position |

For example, stand eight squares from a warden and a beholder. Both
open with a bolt. Dodge sideways and the warden waits to shoot again
while the beholder moves around you. Inside four squares, the beholder
tries to open the gap. A spider waits until you are within six squares.

## Elite monsters

Elites pulse white for eight frames out of every 32. Hover over an elite to see its trait and species together. Two elites
of each kind appear on every floor from 4 to 15. Their size cycles
from small on floor 4 to medium on 5 and large on 6, then repeats.
Each has double the normal HP, shorter recovery and physical armor
that absorbs a quarter of the hit, rounded down. All grant triple XP.

| Trait | Color | What to watch for |
| --- | --- | --- |
| Burning | Orange | Leaves fire on bare ground behind it. Step around the trail or cast Frost. |
| Vampiric | Light red | Melee restores as much HP as the knight actually loses, up to the monster's full health. A blocked hit heals nothing. |
| Explosive | Yellow | On death, warns nearby players for half a second, then sends eight short fire rays out in sequence. Back away before the burst. |
| Enchanted | Cyan | Fires three diverging fireballs at range and closes the gap between volleys. |

Burning trails share the [dragon fire](cavern-combat.md) limit of one new
flame per active tick. They leave other ground objects intact. The two
Explosive timers are independent. A voluntary town visit freezes them.

## How the rosters fit

The eight styles repeat. Each new group of eight floors advances the
medium column by one row and the large column by three, wrapping at the
bottom. Floor 9 brings goblins, wardens and chimeras into a new cave.
Every floor has a unique trio and a unique combination of the 16 tactics.
Species keep their behavior across appearances. Each monster has its own
phase counter. Melee rules still depend on size, and distant monsters wander.

[The asset generator](../tools/depths.py) packs each row into 256 bytes.
[Travel code](../src/engine/depths.asm) installs one species per generation
tick, replacing glyphs, attack poses, hover names, colors and tactic IDs.
[Room profiles](../src/engine/rooms.asm) change the wall cuts, passage
widths and chance of extra links. They keep the center lanes and spawn
pads clear. [Tactics](../src/engine/tactics.asm) use the existing turn
budget, movement checks and shared 16-slot projectile pool.

## Floor 16

![Daemon in the arena with fire on the ground and a cyan portal beside the knight](images/final-arena.png)

A fast [battle theme](cavern-combat.md#music) starts as you enter the Lair.
Daemon is a stationary 4x4 demon with twelve guards. **Kill the two
3x3 giants first.** While either lives, the blue core protects Daemon.
A flashing yellow and white core warns of a strike. Hover over the demon
to see the objective, then his HP and phase.

1. **Guardian** aims fireballs at your position. Dodge across their path.
   Heavy shots deal 20 fire damage and regular ones deal 12.
2. **Inferno** alternates a 10-damage cone and three fireballs. When
   **MOVE! GROUND FIRE** appears, leave the marked location within half
   a second. The eruption deals 12 damage or leaves a temporary flame.
3. **Enraged** attacks faster and adds an eight-way burst. Use the longer
   pause after a burst to attack or drink.

![Daemon in the second phase with a ground fire warning above the arena](images/inferno.png)

Each phase has 160 HP. Daemon takes a quarter of physical shot
damage and half of fire or arcane damage, rounding up per hit.
Right-click melee deals the full amount. The core turns blue for one second between
phases. Adjacent attacks deal 16 physical damage. The fire rings burn
for three seconds and deal 6 fire damage every half second at most.
These numbers are before defenses on Normal. Winning the third phase
ends the game. A slower victory melody plays once while the panel
shows your level and gold. Press Return or click NEW GAME to start again.

A voluntary portal trip freezes the fight. Defeat resets all three phases
and all twelve guards on return. On floors 1 through 15 the dungeon
persists after defeat. All living enemies recover full HP when you descend
from the shop. Slain enemies stay dead.

[The arena](../src/engine/finale.asm) reserves actor 255. Its sixteen solid
tiles route damage to the [phase logic](../src/engine/daemon.asm).
Other floors use that slot for an ordinary monster.

## Repeat the tour

Run both commands from the repository root with ACME and VICE 3.8.

```powershell
python tools/stress.py --tier dungeon --check-depths --model both
python tools/stress.py --tier dungeon --check-play --model both
```

The first requests 1000% emulator speed to shorten the tour. It exercises
the CIA input pins, checks right-click isolation and town resume, checks
both 2x2 staircases, stages a corner of each beside the knight and
checks the return layout. It verifies
2x2 access to all 144 room centers and the exit, all 255 actor footprints,
health, art and tactics on floors 1 through 15. It runs 40 active frames per floor and tests
opening moves, recovery and closer attacks for every regular species.
It tests each elite ability on all three body sizes, including protected
hits, loot under a trail, spread directions and the explosion warning.
The finale check exercises arrival, fire, the heavy shot, T, shop rarity rolls, return,
expiry under the knight, defeat, seal protection, all three phases,
a radial burst, victory and a new game. It checks the lead and drum
triggers over a full battle loop, the switch to town and back, and
the end of the victory theme.
Captures and results go to `build/depth-check/<model>/`.

| VICE 3.8 tour | Frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 9,795 | 12,717 | 13,997 | 18.12% | 0 | 0 |
| PAL | 9,330 | 12,773 | 14,053 | 28.51% | 0 | 0 |

The second command runs the [normal gameplay checks](cavern-combat.md)
at 100% speed. Both check emulated cycles. Different seeds and encounters
can produce different peaks.

### Measuring work at checkpoints

Run `python tools/stress.py --tier dungeon --check-depths --model both --profile-work`
to write `work.json` and a `work_profile` summary in each model's
`results.json`. VICE reads the CIA timer result at existing
`finish_work` stops. No profiling code is added to the game.
The samples include warm-up and omit stretches without stops.
Use the full frame counts and peaks above to judge timing safety.

The first two columns of cycle counts compare `optimize1` at `0d127bb`
and `optimize2` with the same profiling option.

| VICE 3.8 | Samples | Mean before | Mean after | Reduction | 95th percentile before | 95th percentile after |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 4,555 | 4,026.4 | 3,888.4 | 3.43% | 10,189 | 10,082 |
| PAL | 4,090 | 4,215.3 | 4,083.7 | 3.12% | 10,447 | 10,266 |
