# Mixed room sizes in the full dungeon

The scripted benchmark is preserved at `9cc90f3` on
`experiment/mixed-room-sizes`. The original
144-room benchmark remains at `a291a61` on `experiment/full-dungeon`. Both use the
same 32 by 18 playfield, fixed header, minimap and HUD as the smaller
[anchor tour](camera-anchors.md). The 64 by 64 tile world holds 128 by 128
character cells. The 2 by 2 knight moves one cell per step.

## Walk the dungeon

On `experiment/mouse-aim`, run `python tools/stress.py --tier dungeon --play`
or add `--build-only` to produce `build/walk/ntsc/walk.prg`. Use
`--model pal` for PAL. See [controls](controls.md) for the six powers.

Walk mode keeps the same geometry, monsters and treasure. It removes the
reserved lane after placing them. The generator checks connectivity for
the knight across the whole floor and all 144 camera positions before
monsters start moving. Monsters block the knight and each other.

The game samples the keyboard and 1351 every video frame. The knight can move one cell
every eight gameplay ticks. The nearest waypoint to the knight determines
the camera, so the knight can cross a large room away from the scripted
path. Camera pans pause movement. The cursor remains active across both
raster splits. Sprite zero holds the crosshair at $57c0. The other seven
hardware sprites draw up to eight shots by alternating two Nova rays in
one slot. Aim uses the most recent playfield position. Bolt, Twin and
the center shot of Fan use integer line stepping between pixel coordinates.

The orbs redraw one bitmap row per gameplay tick until the displayed
level reaches the current value. The header and mana clocks use 30 NTSC
or 25 PAL video frames per half second. The previous keyboard-only build
is preserved on `experiment/dungeon-walk` at `59d2601`.

### Verify the interactive build

Run `python tools/stress.py --tier dungeon --check-play --model both`.
This launches the same playable PRG with host mouse capture disabled.
The VICE monitor simulates relative POT counter changes and drives CIA1
PB4 for clicks. It checks the cursor pixels across both splits, the
knight label, health and mana levels, hover timeout, every slot, Bolt
direction, regeneration, insufficient mana, a camera pan and timing
counters. Results and screenshots are in `build/walk-check/<model>/`.
The command verifies emulated inputs. Use `--play` to assess physical mouse
feel and the host capture shortcut.

## Run the automated benchmark

```powershell
python tools/stress.py --tier dungeon --visible
python tools/stress.py --tier dungeon --model both
python tools/dungeon_map.py
```

The first command shows the NTSC tour in VICE 3.8. The second validates
both models. Each model writes its own PRG, labels, screenshot and
`results.json` in the reported build directory. The third command draws
the actual starting positions and route in `build/stress/dungeon.svg` and
the numbered rooms and doors in `build/stress/room-plan.svg`.

The default includes 32 warmup frames and a complete 16,274-frame circuit.
Expect around five to seven minutes per model, including monitor checks.
Use `--frames 350` for a short diagnostic or `--build-only` to assemble
without launching VICE. The separate `--tier anchors` keeps the 100-monster
test with longer diagonal pans.

## Level and route

The map has 57 rooms on a 12 by 12 grid. One unit is the footprint of
one room in the original benchmark. It spans several world tiles. The
header shows the room number and its width by height in these units.
The two 3 by 3 halls are rooms 004 and 035. The knight enters room 004
on the top row. Use `--frames 533` to capture the view below.

![The knight in Room 004 in VICE 3.8](images/dungeon-hall.png)

[Open the numbered floor plan with all 109 doors](images/room-plan.svg)

| Height / width | 1 wide | 2 wide | 3 wide |
| --- | ---: | ---: | ---: |
| 1 high | 27 | 6 | 3 |
| 2 high | 4 | 4 | 4 |
| 3 high | 4 | 3 | 2 |

The generator in `tools/dungeon_level.py` carves one open floor per room.
Each entry in `MERGES` gives the left column, top row, width and height
in grid units, starting at zero. Unclaimed units become 1 by 1 rooms.
The generator checks for overlapping rooms and leftover internal walls
before it cuts the doors. Each unit starts with at least one monster and
one treasure drop, so a 3 by 3 hall has nine drops. Gold and potions take
one cell each, swords and shields four. There are 36 drops of each kind.

The knight follows a 1,524-step loop through 144 camera positions, returning
north along the western edge. Of 192 camera connections, 109 pass through
doors and 83 lie inside rooms. The generator checks clearance for the 2 by 2
knight in both directions along all 192. The automated tour uses 144 of
these connections, including 83 doors and 61 pans inside rooms. Each leg
stores a direction and distance. Camera triggers check the knight's
position, direction and current camera index.

Camera positions stay within the level at the edges. A pan inside a hall
keeps the same room number. Every pan pauses simulation and hides the
projectiles. The renderer prepares two rows per video frame from a frozen
snapshot. It then pans horizontally or vertically by four pixels per frame.
Only the swept area is read, including the extra horizontal cell and lower
glyph needed by the scroll renderer.

## Population and timing

| Actor | Footprint | Count |
| --- | --- | ---: |
| Goblin | 1 by 1 | 167 |
| Skeleton | 2 by 2 | 64 |
| Dragon | 3 by 3 | 24 |
| Knight | 2 by 2 | 1 |

The knight uses ID 0. IDs 1 through 255 use the remaining byte values.
One batch of seven or eight monsters acts each gameplay tick, regardless
of visibility. Every monster gets one attempt per 32 ticks. A wall, the
player's reserved test lane or another monster can block a move. Blocked
monsters turn clockwise. Some can become boxed in for long stretches.
The test checks scheduling and simple collision behavior. It does not
include pathfinding, attacks, projectile damage or manual navigation.

During gameplay, 32 independent projectiles advance every frame. Eight
hardware sprites rotate through them, so each projectile appears once
every four ticks. The resulting flicker is expected. Pass `--effects 8`
through `--effects 32` to compare loads.

## Checks and memory

The Python model tracks the whole level, all actors, their footprints,
projectile scheduling, the camera, the room number and dimensions in the
header and the minimap marker. It checks the first gold cover/reveal,
departures, sampled pan phases, arrivals and the final frame against VICE.
Timing checks require zero misses and late splits, the expected frame
period, and 10% free after a 1,280-cycle tail.

The C64 stores five actor arrays at $5200 through $56ff. The table at
$5700 maps cameras to rooms. The 16-bit turn counts occupy $c800 through
$c9ff, followed by the room dimensions at $ca00. Each actor has nine
saved ground cells in $f400 through $fcff. Navigation tables begin at $e900.
The dungeon shares four character fonts, the world map and the screen
copy kernel with the anchor renderer. The 6510 runs with the KERNAL banked out.

## VICE 3.8 circuit results

| Model | Measured frames | Worst work cycles | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: |
| NTSC | 16,274 | 13,329 | 14.54% | 0 | 0 |
| PAL | 16,274 | 13,296 | 25.84% | 0 | 0 |

Including warmup, each run contained 12,224 gameplay ticks and 4,082
transition frames. All 255 monsters moved and each received 382 turns.
The 851 probes checked the positions of all 255 monsters, with 254
appearing on screen at least once at those checkpoints. The totals were
82,291 successful moves (79,189 ending offscreen) and 15,119 blocked
attempts. The longest gap between projectile appearances was four
gameplay ticks.
