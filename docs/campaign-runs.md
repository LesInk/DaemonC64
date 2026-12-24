# Six complete campaigns on Normal

**Cindermaw fell in all six runs.** The [v0.05 review build](release-0.05.md)
took **21m 27s of NTSC time** per campaign on average. The automated
player ran at **5.08×** real time in VICE 3.8, averaging **4m 14s** per
session. The runs exposed a timing problem during ordinary play.

![Run 05 ended at level 21 with 4,038 gold](images/campaign-05-win.png)

## Title to victory

Times are minutes and seconds rounded to the nearest second. Speed uses
the unrounded times. The six campaigns took **7,899,462,679 C64 cycles**
in total, or **2h 08m 44s**. The average was **1,316,577,113 cycles**.

| Run | Seed | Cycles | Game | Host | Speed | Level | XP | Kills | Deaths | Gold | Misses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 01 | 16733 | 1,290,358,724 | 21:02 | 4:07 | 5.10× | 20 | 5,207 | 551 | 1 | 1,589 | 6 |
| 02 | 65418 | 1,381,218,085 | 22:31 | 4:30 | 5.00× | 20 | 5,355 | 540 | 2 | 1,102 | 6 |
| 03 | 5002 | 1,374,996,322 | 22:24 | 4:30 | 4.98× | 21 | 6,095 | 628 | 1 | 2,037 | 4 |
| 04 | 11743 | 1,244,151,303 | 20:17 | 3:57 | 5.13× | 20 | 5,507 | 581 | 0 | 2,890 | 2 |
| 05 | 5401 | 1,281,469,471 | 20:53 | 4:10 | 5.02× | 21 | 5,746 | 596 | 0 | 4,038 | 5 |
| 06b | 57609 | 1,327,268,774 | 21:38 | 4:07 | 5.25× | 21 | 5,779 | 591 | 0 | 3,290 | 6 |

Download the [six results](data/campaigns/runs.csv), [96 floor records](data/campaigns/floors.csv),
[123 character-level intervals](data/campaigns/levels.csv),
[deaths and boss phases](data/campaigns/encounters.csv) or
[interrupt traces](data/campaigns/interrupts.csv).

## What to test next

**Try the same route with and without a spare town scroll.** On all four
deaths the knight had 16 items in the bag, no potions and no scrolls.
Two deaths occurred on floor 9, one on floor 13 and one in the Lair.
The three players who prioritized a replacement scroll made more trips
to town, averaged 63 equipment changes against 47 and finished with
3,406 gold on average against 1,576. All three survived without dying.
The next comparison should hold the map and loot constant before changing
potion odds or shop prices.

**Check the jump at floor 9 and the relief on floor 15.** Floor 9 had
the highest average HP loss before the Lair. Returning after defeat
added fights and time to two of those runs. Floor 15 awarded the most
XP, yet no player used a health potion there. Compare incoming damage
and equipped defenses across floors 8, 9, 14 and 15 before raising
enemy damage across the board.

**Keep the boss as a level 20–21 target for the next test.** Five players
won on their first attempt. Run 02 entered with zero MP and no mana potions.
It reached phase three, died with 110 boss HP remaining, sold its bag
and returned with full supplies. The same level 20 character and equipment
won with 20 HP remaining. Try other builds and human players before treating
that success rate as typical.

![Run 02 ran out of mana and health in the Lair](images/campaign-02-defeat.png)

## Floor averages

The final column counts deaths across all six runs. Other columns are
means. HP loss sums observed decreases, including damage later healed.

| Floor | Level out | Seconds | Kills | XP | HP lost | Health drinks | Mana drinks | Deaths |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 01 | 1.7 | 84.6 | 37.2 | 55.5 | 33.7 | 2.3 | 6.0 | 0 |
| 02 | 3.2 | 77.7 | 37.7 | 98.5 | 14.7 | 0.3 | 12.3 | 0 |
| 03 | 4.7 | 76.7 | 33.7 | 122.8 | 40.0 | 1.7 | 4.8 | 0 |
| 04 | 6.2 | 78.8 | 32.3 | 165.0 | 32.8 | 1.3 | 3.7 | 0 |
| 05 | 7.7 | 76.4 | 27.2 | 165.0 | 42.0 | 2.0 | 6.3 | 0 |
| 06 | 9.2 | 73.5 | 30.7 | 203.8 | 31.3 | 1.0 | 8.2 | 0 |
| 07 | 10.3 | 71.7 | 35.2 | 262.8 | 47.2 | 1.5 | 7.0 | 0 |
| 08 | 12.2 | 79.5 | 37.2 | 335.7 | 23.5 | 0.5 | 9.8 | 0 |
| 09 | 13.7 | 99.3 | 50.7 | 530.3 | 62.3 | 2.2 | 16.3 | 2 |
| 10 | 15.0 | 76.2 | 42.2 | 441.3 | 43.2 | 0.8 | 12.2 | 0 |
| 11 | 16.2 | 81.0 | 44.3 | 565.5 | 28.2 | 0.5 | 10.5 | 0 |
| 12 | 17.5 | 82.7 | 38.5 | 558.8 | 35.2 | 0.5 | 13.2 | 0 |
| 13 | 18.2 | 77.8 | 38.3 | 564.8 | 51.7 | 0.8 | 11.3 | 1 |
| 14 | 19.3 | 75.2 | 38.3 | 572.2 | 26.7 | 0.3 | 13.2 | 0 |
| 15 | 20.3 | 70.6 | 43.2 | 712.8 | 14.2 | 0.0 | 9.5 | 0 |
| 16 | 20.5 | 105.4 | 14.7 | 259.8 | 169.2 | 3.5 | 3.5 | 1 |

## Frame timing

**The zero-miss target failed on all six runs.** The game completed
462,047 updates. Excluding 32 warmup updates per run, the raster counters
recorded 29 missed frames across 461,884 measured frame intervals
(0.0063%) and zero late screen splits. The longest measured update took
27,662 cycles against a 17,095-cycle NTSC frame. The shorter
[release checks](release-0.05.md) still describe their own workloads.

Runs 05 and 06b captured the interrupted program counter at every miss.
All 11 addresses were in the [a_publish wait loop](../src/engine/anchors.asm)
between `$1101` and `$110b`. The loop waits for the lower border to update
characters and colors. The next frame's interrupt found it still waiting.
All 11 had the menu closed and two had a camera pan pending. Instrument
entry into that loop and the work immediately before it to find what
pushed those updates past the drawing window. The trace locates the
wait, while the earlier source of the extra work is still unknown.

## How the player works

The [external player](../tools/play_campaign.py) launches the interactive
PRG in a private VICE 3.8 x64sc session. It checks the program against the
local build with symbols, presses Return on Normal and uses the live shop,
stairs, portals, inventory and point allocation screens. It simulates key
and button closures at the CIA input reads and relative 1351 movement via
the previous paddle samples. It never writes the knight's position, gear,
health, gold, XP, monsters, map or campaign seed. Development travel is off.

The controller knows the full 128 by 128 map, including unexplored terrain.
It finds a shortest path for a 2 by 2 knight, makes short detours for loot,
targets visible enemies and reacts every four to eight game ticks. It favors
Twin, uses adjacent melee when conserving mana and spends each batch on
two DEX, two CON and one INT. It values gear by rarity and item level.
This measures an efficient route with very fast menu inputs. A person
exploring unfamiliar rooms or comparing equipment will take longer.

Runs 01 to 03 restocked as soon as supplies ran low, sometimes spending
their last scroll. Runs 04 to 06b favored selling a full bag and buying
a replacement scroll first. The strategies used different random seeds.
A separate attempt named `quest06` stopped on floor 4 when an open portal
returned the knight to town during stat allocation. The controller had
expected the dungeon. It now accepts the shop too. The replacement began
from the title on a fresh seed. All totals use complete runs only.

## Reading the numbers

- Timing starts at the title input that starts a new game and ends at
  the first controller observation of victory. The final sample can follow
  the killing blow by several ticks. This includes town, generation,
  movement, camera transitions, menus, deaths and retries. Boot and idle
  title time fall outside the C64 measurement.
- The CIA2 timers count elapsed machine cycles, including raster interrupts
  and VIC bus time. Divide by **1,022,727** for NTSC seconds. A video frame
  is **17,095 cycles**. The summary checks the 32-bit timer against completed
  ticks and missed frames. Run 02's early logger counted an extra 2³² cycles
  on floor 3. The exported data retain the measured low bits and use the
  frame count to select the correct timer epoch. The current player also
  checks the game's elapsed-frame counter as it goes.
- Host time begins when the controller connects and includes title polling,
  Python decisions, monitor traffic and captures up to victory. The
  multiplier is game seconds divided by host seconds per process. Up to
  three sessions ran together. Adding their host times counts overlapping
  time more than once.
- Floor 1 includes initial shopping and generation. Each floor ends when
  the next one is ready for input, or at victory. Floor 16 includes any
  rematch and shopping after defeat. Character-level intervals start when
  the new level is first observed, before spending the points. The last
  interval ends at victory.
- Kills count observed transitions from positive monster HP to zero, including
  returning guards and the boss. XP uses the game's actual thresholds and
  remaining progress. The game awards ordinary XP after the death flash.
  An HP transition and an award can therefore fall in different samples.
  HP loss, steps, field pickups and potion use are net changes between
  decisions. A pickup and drink in the same interval can cancel out.
  `spent` covers supplies. The initial weapon and death penalty are separate.
  `shops` excludes the starting purchase. Equipment columns use one hex
  byte per worn slot in [save order](save-format.md).

## Repeat the test

Build the matching interactive program and symbols once. Each run needs
a fresh output directory. The default VICE path is the local 3.8 install.
Use `--vice` to supply another x64sc path and `--program` to check a packaged
PRG against the build. Without `--program`, the player uses the local
`build/walk/ntsc/walk.prg`.

```powershell
python tools/stress.py --tier dungeon --play --build-only --model ntsc
python tools/play_campaign.py --out build/trial1
python tools/play_campaign.py --out build/trial2 --delay 26 --frugal
python tools/summarize_campaign.py build/trial1 build/trial2 --out build/trial-tables --archive build/trials.zip
```

The title delay changes when the controller presses Return. It does not
guarantee a specific seed. Each folder contains the actual seed, settings,
input trace, event journal, totals and screenshots. The [summary tool](../tools/summarize_campaign.py)
checks for all sixteen floors, a living knight and a defeated phase-three
boss. Its optional ZIP includes the normalized logs, control traces,
screenshots and CSV files. Timing failures remain visible even on a win.
