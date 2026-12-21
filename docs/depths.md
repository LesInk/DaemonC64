# Dungeon floors

Use the C64 **+** and **-** keys to change floors from anywhere in play.
With the US symbolic VICE layout these are **Shift + =** and **-** on
the main keyboard. Release the key between floors. Wait for the CARVE
bar to finish. The two digits by the selected skill give the floor number.

- **+** in town enters floor 1. Once in the dungeon it takes you one floor
  deeper, just like the dark-blue stair. Floor 64 is the limit.
- **-** goes up one floor, like the light-blue stair. From floor 1 it
  opens the shop. Trading pauses and preserves the live floor.
- Descending lands the knight near the entrance. Ascending lands the
  knight beside the previous floor's exit. Enemies wait for your first
  gameplay command after generation.

Only one 128 by 128 character grid fits in memory. The game keeps the
campaign seed and rebuilds the same layout when you return. Your health,
mana, belt, gold, equipment and backpack travel with you. Kills, exploration,
projectiles and items on the ground reset on a change of dungeon floor.
Pick up anything you want to keep. Restart in settings starts a new campaign.

## Try the first eight floors

Each row gives the room style and three species on that floor. All 255
creatures get scheduled turns, including those outside the camera.
Damage and health still use the [original size classes](cavern-combat.md).
Balancing is pending.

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
art and tactics on each floor. It runs 40 active frames per floor and tests
opening moves, recovery and closer attacks for every species. Captures and
results go to `build/depth-check/<model>/`.

| VICE 3.8 tour | Frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 22,153 | 13,221 | 14,501 | 15.17% | 0 | 0 |
| PAL | 22,153 | 13,187 | 14,467 | 26.40% | 0 | 0 |

The second command runs the [normal gameplay checks](cavern-combat.md)
at 100% speed. Both check emulated cycles. Different seeds and encounters
can produce different peaks.
