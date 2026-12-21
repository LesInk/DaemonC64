# Dungeon floors

Use the C64 **+** and **-** keys to change floors from anywhere in play.
With the US symbolic VICE layout these are **Shift + =** and **-** on
the main keyboard. Release the key between floors. Wait for the CARVE
bar to finish. The two digits by the selected skill give the floor number.

- **+** in town enters floor 1 or resumes the suspended floor. In the
  dungeon it takes you one floor deeper, like the dark-blue stair.
  Floor 16 is the limit.
- **-** goes up one floor, like the light-blue stair. From floor 1 it
  opens the shop. Trading pauses and preserves the live floor.
- Descending lands the knight near the entrance. Ascending lands the
  knight beside the previous floor's exit. Each arrival waits for a
  successful movement step, including when you return from town.
- **T** opens a [town portal](controls.md#town-scrolls) during play.
  The shop pauses the live floor. Descend to return to the portal.

Only one 128 by 128 character grid fits in memory. The game keeps the
campaign seed and rebuilds the same layout when you return. Your health,
mana, experience, stats, unspent points, belt, gold, equipment and backpack travel with you. Kills, exploration,
projectiles and items on the ground reset on a change of dungeon floor.
Pick up anything you want to keep. Restart in settings starts a new campaign.

## Try the first eight floors

Each row gives the room style and three species on that floor. All 255
creatures get scheduled turns, including those outside the camera.
A small monster starts with 4 HP and gains 1 per floor after the first.
Medium monsters start with 10 and gain 2. Large ones start with 24 and
gain 3. On floor 15 these totals are 18, 38 and 66 HP. Melee damage
still follows [size](cavern-combat.md). Deeper floors also increase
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

![Cindermaw in the arena with fire on the ground and a cyan portal beside the knight](images/final-arena.png)

The Lair is a single open room. **Defeat Cindermaw to win**, even with
guards still standing. The red 4x4 demon has 160 HP and holds the
center of the arena. Hover over any part of the demon to see its HP.
Twelve leeches, skeletons and golems guard the room. There is an up
stair and no down stair.

- Sidestep the large fireball. The first shot comes after one active
  second, then every 1.5 seconds if there is a free missile slot.
  A hit deals 12 fire damage before defenses.
- Stay clear of the orange flames. Each patch lasts three active seconds.
  Stepping or standing on one deals 4 fire damage before defenses.
  The normal hit protection interval applies.
- The entrance stair takes you back to floor 15. A town scroll lets you
  resupply without resetting the fight. Even the flames and projectiles
  wait until your first step back in the arena.

[The arena code](../src/engine/finale.asm) reserves actor 255 on this
floor. Its sixteen solid tiles all route damage to a single HP counter.
The boss stays out of the mobile actor lists. The other floors use that
slot for an ordinary monster.

## Repeat the tour

Run both commands from the repository root with ACME and VICE 3.8.

```powershell
python tools/stress.py --tier dungeon --check-depths --model both
python tools/stress.py --tier dungeon --check-play --model both
```

The first requests 1000% emulator speed to shorten the tour. It exercises
the CIA input pins, checks right-click isolation and town resume, stages
both stair tiles beside the knight and checks the return layout. It verifies
2x2 access to all 144 room centers and the exit, all 255 actor footprints,
health, art and tactics on floors 1 through 15. It runs 40 active frames per floor and tests
opening moves, recovery and closer attacks for every regular species. The
finale check exercises arrival, fire, the heavy shot, T, shopping, return,
expiry under the knight, victory by mouse attack and a new game. Captures and
results go to `build/depth-check/<model>/`.

| VICE 3.8 tour | Frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 6,648 | 13,646 | 14,926 | 12.69% | 0 | 0 |
| PAL | 6,638 | 13,633 | 14,913 | 24.13% | 0 | 0 |

The second command runs the [normal gameplay checks](cavern-combat.md)
at 100% speed. Both check emulated cycles. Different seeds and encounters
can produce different peaks.
