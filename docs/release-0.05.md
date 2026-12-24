# DaemonC64 v0.05

![A horned daemon breathes fire across the DaemonC64 title. The controls and Normal difficulty appear below the flames.](images/title.png)

[Download v0.05](https://github.com/LesInk/DaemonC64/releases/tag/v0.05). The [Windows installer](../installer/README.md)
sets up the NTSC game and a private copy of VICE 3.8 for your Windows
account. It downloads about 40 MB during setup. This build is self-signed,
so Windows may display an unknown publisher warning. No administrator
rights are required. Uninstalling through Windows keeps your saves.

For a C64 or an existing emulator, choose **NTSC** or **PAL**. Each PRG contains
the whole campaign, including the title, music and victory screen.
A drive is optional. See [Controls](controls.md) for VICE 3.8 setup.

Press **F3** to select Casual, Normal or Nightmare. Press **Return** or
click to begin. Buy equipment with your 20 gold, select a skill and
click **DESCEND**. Combat waits until you take your first step.

## What to try

- **Compare gear.** Hover over a drop and read **EQ** on the right.
  Its color and number show the rarity and level of the equipped item.
  A dash pair marks an empty slot. Open **C** and **I** to swap items.
  **Space** closes both. In town, **Shift-click** sells an item.
- **Fight from cover.** Hold **Shift** to shoot from your position.
  Try **R** to heal a quarter of maximum HP and **F** to block damage.
  Check the timers on Nova and Cross. An epic amulet or shield improves
  the corresponding support spell.
- **Watch elite monsters.** From floor 4, watch for a white pulse.
  Hover to see the trait. Move away from explosive enemies when they die.
  A red number on the left shows damage taken.
- **Revisit a floor.** Clear part of a room and take the stairs both ways.
  Check the [map and dropped equipment](depths.md). Voluntary town
  portals freeze the entire active fight. Defeat heals all survivors
  on return. In the Lair the full encounter resets.
- **Try the finale.** Break both seals, avoid fire rings and watch
  for the blue pause between phases. Cindermaw has three 160 HP phases.
  Winning shows your level and gold.

![The arena during Cindermaw's second phase](images/inferno.png)

## Saving a campaign

From the dungeon press **Esc**, choose **SAVE DRIVE 8**, then confirm
**YES OVERWRITE**. Check for **SAVED CINDER05**. On the next boot press
**F5** to resume in town. Descend to the saved floor's entrance.

![The options screen confirming a successful save to CINDER05](images/saved.png)

There is **one save slot**. Keep a copy before replacing a favorite
character. The file holds the character, inventory, difficulty, shop,
campaign seed and ordinary floor records. It does not capture an exact
combat frame. Surviving monsters restart at full strength in their
original locations. Shots, loose monster coins and potions, active fires
and portals disappear. The final arena starts over.

Kills, discovered views and collected starting supplies persist across
the first 15 floors. The game also remembers the latest 28 equipment
placements across those floors. A collected item clears its entry.
A blocked item can move nearby or be absent on that visit. This limit
applies to reconstruction. More equipment can remain on the live floor.

The [save file reference](save-format.md) shows the format version,
character data, floor records and checksum in a sample save.

The [memory budget](capacity.md) explains the space tradeoffs. Opening
the full map takes about 1.4 seconds on NTSC or 1.6 seconds on PAL.
Play pauses while the game draws it. Disk transfers also pause play
and sound.

## Balance trials

The [test driver](../tools/campaign_reference.py) stages distinct kills
on each generated floor and assigns the earned points evenly. The game
computes XP and loot. A scripted player then fights the arena in real
time on the emulated C64 clock. These trials give repeatable inputs for
comparing builds. Human survival, exploration time and potion use on
the first 15 floors still need playtesting.

### Field supplies and shopping

Each run samples 48 kills per floor on Normal. The driver samples half
the placed gear on average, a room pickup opportunity every two kills,
and three quarters of health potion rolls. It requests one drink of
each type per 16 kills. A missed drink stays missed. The shop run
spends starting gold and sampled monster coins through the actual
shop buttons before entering the arena. Each bottle costs 30 gold.
Both runs start the fight with full HP and mana. Only the shop run
buys refills. The same sequence of collection choices is used for
each pair, even if an item has no free space to drop.

| Seed | HP / mana bottles before buying | Gold spent | Field only, NTSC | Restocked, NTSC | Field only, PAL | Restocked, PAL |
| --- | --- | ---: | --- | --- | --- | --- |
| $4213 | 0 / 0 | 240 | Lost in phase 1 | Won with 10 HP | Lost in phase 2 | Won with 36 HP |
| $8725 | 3 / 2 | 90 | Lost in phase 3 | Won with 14 HP | Won with 11 HP | Won with 33 HP |
| $b671 | 4 / 0 | 120 | Lost in phase 2 | Lost in phase 3 | Lost in phase 2 | Won with 9 HP |

All twelve characters reached level 22. The player won **one of six**
fights with field supplies and **five of six** after buying refills.
The $8725 pair ended with different gear on both systems. The shopping
run had one fewer legendary piece. The other two seeds matched equipment
within each pair. These are small samples, and the outcome can also vary
with monster movement and timing.

The next playtest should check whether a first-time player can reach
the shop with enough money and recognize that restocking is worthwhile.
Keep the boss at 160 HP per phase during that test. The deep-floor
[rarity weights](equipment.md#rarity-by-floor) now shift some legendary
drops to rare on floors 11-16. Mythic and unique odds stay the same.

### Character strength

The separate five-build test uses fixed equipment and tactics. Each
result counts victories out of five character builds on Normal.

| Character level | 5 | 10 | 15 | 20 | 25 | 30 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 0 | 0 | 0 | 4 | 5 | 5 |
| PAL | 0 | 0 | 0 | 3 | 5 | 5 |

The full-collection test uses seed $4213, all successfully placed
monster gear and a full belt. With 24 kills per floor, level 17 lost
in the third phase on both machines. The 48-kill trial won at level 22
with 36 HP left on NTSC and 33 on PAL. With 80 kills per floor, level 26
won on both. The [balance review](balance.md) records the earlier
measurements and tuning decisions.

![Victory at level 26 after the 80-kill campaign test](images/victory.png)

## Reproducing the checks

Use [the verification commands](../PROJECT_PLAN.md#verification) to build
both standards. Run one command at a time. For the supply comparison,
repeat these commands for seeds `0x4213`, `0x8725` and `0xb671`, using
different output directories to keep the results.

```powershell
python tools/stress.py --tier dungeon --model both --check-campaign 48 --campaign-seed 0x4213 --field-supplies --output build/field-4213
python tools/stress.py --tier dungeon --model both --check-campaign 48 --campaign-seed 0x4213 --restock --output build/shop-4213
python tools/check_saves.py
python tools/stress.py --tier dungeon --model both
python tools/stress.py --full --model both
```

The [save suite](../tools/check_saves.py) creates and overwrites a file
using VICE's host filesystem drive, restores it across sessions, and
tries a damaged file, a short file and a missing file. It checks a
dropped shield, both entrance coins, a slain monster, discovery, a trip
between floors and the gold penalty. A physical disk drive remains
untested. Use a separate writable directory for play.

## DaemonC64 title and verification

The [title artwork](../src/art/title.hires) is a 320 by 200 high-resolution
VIC-II bitmap. The first 8,000 bytes hold the pixels in character-cell
order. The remaining 1,000 bytes select two colors per 8 by 8 cell.
The [opening routine](../src/engine/opening.asm) draws the controls below
the flames. Changing difficulty updates only the middle 16 columns.
The dungeon reuses the title memory once play starts.

The renamed programs keep the original `CINDER05` save format. The NTSC
and PAL title and save tests cover starting a new game, switching all
three difficulty settings, writing, overwriting and restoring a character,
and handling missing, damaged or short files. Both builds also restored
copies of saves from the earlier v0.05 review. The separate floor tests
reached victory on both systems.

| Model | Save and compatibility checks | Floor test | Missed frames | Late splits |
| --- | ---: | ---: | ---: | ---: |
| NTSC | 7 passed | 16 floors, 7,335 frames | 0 | 0 |
| PAL | 7 passed | 16 floors, 7,280 frames | 0 | 0 |

| DaemonC64 release file | SHA-256 |
| --- | --- |
| NTSC | `60f794f783f8f99883653b3c3a7946854fc3763255d3f497e5c1e82d34a70802` |
| PAL | `df9054629a273008bba0e2c71ff433f92228f9bc5618d0d0024af77d74acade2` |
| Windows setup (self-signed) | `6ba166647d348fdda223cfc5c700c6432e5cc2ae416f9c7758147b1cc1ab4d6c` |

## Verification in VICE 3.8

The longer runs below used the earlier v0.05 build before the title
redesign. Their original checksums are retained for comparison.

**Open timing issue.** Six subsequent [complete NTSC campaigns](campaign-runs.md)
all reached victory, with 29 missed frames and zero late splits in aggregate.
The zero-miss result below covers the scripted checks only.

The 40 playable checks measured **316,498 frames**. Every run passed
the 10% reserve requirement after the 1,280-cycle allowance. A loss
in a balance trial is a combat outcome. Timing, state and progression
checks still run through defeat.

| Model | Playable checks | Measured frames | Lowest reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: |
| NTSC | 20 | 161,425 | 10.53% | 0 | 0 |
| PAL | 20 | 155,073 | 22.30% | 0 | 0 |

The stock-speed [combat checks](cavern-combat.md) cover 11,017 NTSC
and 9,873 PAL frames. The equipment, floor, boss, campaign and save
checks request accelerated emulation and measure C64 cycles. Disk
transfer time is outside the gameplay timer. The separate
[dungeon tour](full-dungeon.md) tested 255 moving monsters and 144
pans over 16,274 measured frames per system.

The [long benchmark](running-stress-tests.md) measures the earlier
block-out renderer. Both systems passed all eight scenarios, each
with 300 warmup frames and 18,000 measured frames. Across those
288,000 frames there were zero misses or late splits. The minimum
reserve after that benchmark's 1,024-cycle allowance was 12.42% on
NTSC and 24.04% on PAL.

Each playable run's PRG checksum matched the corresponding earlier review file.
Fresh builds also matched both playable programs and the two different
benchmark programs on each standard. These measurements cover the
specified inputs. Other combinations of monsters, skills and camera
movement can still produce a more expensive frame.

| Earlier v0.05 file | SHA-256 |
| --- | --- |
| NTSC | `07a0f24a030e75fd7f84b93d6fa4ab61f7001ab8bf4e263c5df9363457d83346` |
| PAL | `09631d432c1beca9cceec7c77c60fcacd1d23e29b5dd0af13c01d1a27faeef0e` |
