# Full dungeon stress test

This is the assembly benchmark on `experiment/full-dungeon`. It uses the
same 32 by 18 playfield, fixed header, minimap and HUD as the smaller
[anchor tour](camera-anchors.md). The 64 by 64 tile world holds 128 by 128
character cells. The 2 by 2 knight moves one cell per step.

## Run it

```powershell
python tools/stress.py --tier dungeon --visible
python tools/stress.py --tier dungeon --model both
python tools/dungeon_map.py
```

The first command shows the NTSC tour in VICE 3.8. The second validates
both models. Each model writes its own PRG, labels, screenshot and
`results.json` in the reported build directory. The third command draws
the actual starting positions and route in `build/stress/dungeon.svg`.

The default includes 32 warmup frames and a complete 16,274-frame circuit.
Expect around five to seven minutes per model, including monitor checks.
Use `--frames 350` for a short diagnostic or `--build-only` to assemble
without launching VICE. The separate `--tier anchors` keeps the 100-monster
test with longer diagonal pans.

## Level and route

The level has 144 rooms in twelve rows. Chambers have clipped corners,
alcoves or pillars. Each starts with at least one monster and one treasure
drop. Gold and potion icons occupy one cell, swords and shields four.
There are 36 drops of each kind. The map generator checks that the knight
fits through all 192 passages in both directions.

The scripted walk snakes through the dungeon, then returns north along the
western edge. It takes 1,524 steps. Its 144 direction and distance records
replace a per-step script. Doors check player position, direction and room.
Direct indexing keeps exit lookup independent of the number of doors.
The 48 additional shortcuts receive geometry checks. The tour exercises
the other 144 passages in VICE.

Room centers and cameras use separate coordinates. Near the edges the
camera stays within the level while the knight can enter the outer rooms.
Each crossing pauses simulation and hides the projectiles. The renderer
prepares two rows per video frame from a frozen snapshot. It then pans
horizontally or vertically by four pixels per frame. Only the swept area
is read, including the extra horizontal cell and lower glyph needed by the
scroll renderer.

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
projectile scheduling, the camera and the minimap marker. It checks the
first gold cover/reveal, departures, sampled pan phases, arrivals and the
final frame against VICE. Timing checks require zero misses and late
splits, the expected frame period, and 10% free after a 1,280-cycle tail.

The C64 stores five actor arrays at $5200 through $56ff, 16-bit turn counts
at $c800 through $c9ff and nine saved ground cells per actor at $f400
through $fcff. Navigation tables begin at $e900. Four sprite-independent
character fonts, the world map and the screen copy kernel are shared with
the anchor renderer. The 6510 runs with the KERNAL banked out.

## VICE 3.8 circuit results

| Model | Measured frames | Worst work cycles | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: |
| NTSC | 16,274 | 13,231 | 15.12% | 0 | 0 |
| PAL | 16,274 | 13,224 | 26.21% | 0 | 0 |

Including warmup, each run contained 12,224 gameplay ticks and 4,082
transition frames. All 255 monsters appeared across the 851 probes. Each
received 382 turns. The totals were 70,271 successful moves (67,565 ending
offscreen) and 27,139 blocked attempts. A dragon in a tight space managed
just two steps. The regular turn schedule does not guarantee progress in
traffic. The longest gap between projectile appearances was four gameplay
ticks.
