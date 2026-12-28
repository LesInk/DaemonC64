# Content budget with hardware scrolling

These are planning estimates for the assembly game. Counts for new skills,
monsters and terrain styles are alternatives competing for the same space.
A new skill using an existing shot pattern is considerably cheaper than
one needing its own animation, collision rule and AI.

## Resident game

The NTSC and PAL games each have **2,897 bytes free** across 15 measured
regions. The largest block is **1,882 bytes at `$f8a0-$fff9`**. ACME checks
the boundaries. The playable tests fill each nonempty gap with a known
value and check it at the end of the run, including RAM behind I/O.

Run `python tools/stress.py --tier dungeon --play --build-only --model both`
to measure a new build. Each `build/walk/<model>/memory.json` lists the
first unused address, exclusive upper limit and byte count from the
ACME symbols. This count excludes the 16 KiB live dungeon, the 2 KiB
shared by camera, map and save routines, and other unlisted gaps.
The count includes the measured gap after combat in RAM behind I/O.
The PRG includes padding between fixed addresses, so file size alone
cannot tell us how much room remains for gameplay.

| End label | First unused address | Next region | Bytes |
| --- | ---: | ---: | ---: |
| battle_lead_end | $096a | $0971 | 7 |
| drum_end | $0de6 | $0e4e | 104 |
| adventure_end | $1f77 | $2000 | 137 |
| resident_end | $42d3 | $42f8 | 37 |
| hover_end | $5f9a | $6000 | 102 |
| panels_end | $6fef | $7000 | 17 |
| effects_end | $7400 | $7400 | 0 |
| music_end | $778d | $77c0 | 51 |
| depth_end | $ccb5 | $cd00 | 75 |
| panel_data_end | $cff7 | $d000 | 9 |
| combat_end | $ded5 | $e000 | 299 |
| trade_end | $e8b1 | $e900 | 79 |
| panel_keys_end | $eef6 | $ef00 | 10 |
| options_end | $f3a8 | $f400 | 88 |
| underlays_end | $f8a0 | $fffa | 1882 |
| **Total** | | | **2,897** |

### Second optimization pass

| Playable build | Free RAM | Largest free block | PRG bytes |
| --- | ---: | ---: | ---: |
| Starting point `9d15c8c` | 147 | 68 | 63,478 |
| `optimize1` at `0d127bb` | 2,128 | 638 | 63,392 |
| `optimize2` | 2,897 | 1,882 | 60,329 |

The second pass recovered **769 additional bytes**. Moving inspection,
aiming, gold and music data into the smaller gaps joined the last two
regions into a single block above the monster underlays. The highest
initialized address fell to `$f3a7`, removing **3,063 bytes** from the
file, including padding. The game still uses one PRG and generates its
dungeon in RAM. The four full and five compact underlay planes occupy
`$f400-$f89f`. Generation clears them before use.

| Change | Free bytes after change | Gain |
| --- | ---: | ---: |
| Borrow serial workspace and simplify frame dispatch | 2,406 | 278 |
| Reuse bitmap addresses and combine the orb drawing routines | 2,552 | 146 |
| Compile actor tile IDs into movement and share collision checks | 2,657 | 105 |
| Skip duplicate horizontal copies and share camera address patches | 2,798 | 141 |
| Share rotated velocity data for projectiles | 2,818 | 20 |
| Share hover data with collision flags and streamline mouse input | 2,885 | 67 |
| Align world pointers and precompute the first screen column | 2,903 | 18 |
| Distinguish a mouse click during the keyboard scan from right Shift | 2,897 | -6 |

The [zero-page layout](../src/engine/zero-page.asm) initializes 192 bytes
in six ranges from a boot image at `$8800-$88bf`. The game borrows
`$90-$bf` after the title reader returns. Two 33-byte panel rows fit at
`$574e-$578f`, followed by the 48-byte KERNAL backup at `$5790-$57bf`.
The [disk routine](save-format.md#returning-to-play-after-saving) restores
the ROM workspace before disk I/O and the current game state afterward.

The [world table](../tools/cavern_art.py) uses the 65 tint bytes at
`$0380-$03c0` for targeting and collision. Left-hand item cells always
read their ink from the right half, so those tint indices are available.
Bits 0-4 give the hover message. Bit 7 blocks movement, bit 6 reserves
a tile for the player and bit 5 identifies an unambiguous enemy.
The shared leg tiles still require a position check. The two 128-entry
world row address tables share page `$0c` without indexed page crossings.

The [scrolling kernel](../src/engine/pan-copy.asm) uses 1,008 bytes,
including alignment. See the [frame measurements](cavern-combat.md#reproduce-the-checks)
and [16-floor tour](depths.md#measuring-work-at-checkpoints) for cycle costs.

### First optimization pass

Compared with `9d15c8c`, the original 16
regions gained **1,981 bytes**. The largest gap grew from 68 to 638 bytes.
The PRG shrank by 86 bytes, from 63,478 to 63,392. Most of the recovered
space is between fixed addresses inside the file.

| Change | Measured free space after the change | Gain |
| --- | ---: | ---: |
| Starting point | 147 | |
| Zero page and contiguous save fields | 1,590 | 1,443 |
| Camera, screen updates, projectiles and frame dispatch | 1,866 | 276 |
| Actor drawing, generation, discovery and HUD | 1,973 | 107 |
| Staging buffers, shared potion logic and idle HUD work | 2,128 | 155 |

The first pass put 144 bytes of initialized state in five zero-page
ranges. A direct load that formerly needed three bytes and four cycles
now uses two bytes and three cycles.
Indexed instructions have different costs. IRQ code, indirect pointers,
the processor port and the KERNAL serial workspace constrain the layout.
Inventory levels, stock, pending stat edits and scratch data fit in
`$06cc-$06fd`, inside a page already cleared at campaign startup.
The first camera pass reduced the kernel from 1,392 to 1,151 bytes.

### Startup and resident music

The playable game runs its one-time reset and startup routines at
`$8600` in the future dungeon buffer. The title menu also uses
`$9000-$9bff`. The first dungeon can overwrite both areas. Restarting
a campaign goes through `init_campaign`, which stays resident.

Moving those routines freed 172 bytes for the new [battle theme](cavern-combat.md#music).
The melody occupies 71 bytes at `$0923`. The [drum routine](../src/engine/battle.asm)
uses 88 bytes at `$0d8e`. The drum pattern, victory sequence and drum
settings occupy `$6f86-$6fee` alongside the shop and panel code.

Lowering the two leads costs 32 bytes. Original uses 22 bytes for
eleven additional pitch words so the bass and other dungeon tracks
can keep their tuning. Daemon Battle needs five more pitch words
(10 bytes) in the table it shares with town and victory.

After setup, the [save validator](../src/engine/validate-save.asm) reuses
`$0810-$090f` in the retired initialization code. This keeps F5 and
in-game loading in one PRG. The [packer](../src/engine/pack-game.asm)
copies the 23 consecutive scalar bytes at `$02-$18` in their original
[file order](save-format.md). The same five pages hold the staged record.

### How v0.05 fits

The previous twelve regions had 1,613 free bytes. Replacing the permanent
2,048-byte wall plan and simplifying the camera route freed 2,583 bytes.
Counting another 49 bytes after combat brought the measured space to 4,245
before adding features. The additions took 3,160 bytes net.

- [Atlas](../src/engine/atlas.asm) reads the active floor while paused.
  [View tables](../src/engine/view.asm) reuse 12 row and column boundaries.
- [History](../src/engine/history.asm) uses 69 bytes per ordinary floor.
  Thirty-two bytes record kills, 18 record visited camera views and 19
  record collected room and starting supplies. Fifteen records take
  1,035 bytes. The [equipment log](../src/engine/ground-log.asm) uses
  141 more bytes for 28 placements and a cursor.
- In v0.05 the [title](../src/engine/opening.asm) and reader both occupied
  the initial world buffer. The first dungeon overwrote them. The score,
  artwork, mechanics and every floor are in each 63,373-byte PRG.
- [Saving](controls.md#saving-and-loading) temporarily uses three pages
  of camera memory to preserve the machine state and five pages for a
  1,280-byte record. Including the two-byte PRG header, the save is
  **1,282 bytes**. It is the only file the game reads or writes.
  The [save layout](save-format.md#file-layout) accounts for every byte,
  including the 12 unused bytes.

### What changed since v0.03

Counting the same twelve regions, the budget grew from 2,144 bytes
in v0.03 to 9,554 after the size pass. The campaign, portals, shop
changes and character advancement used 2,691 of those bytes by v0.04.
The equipment, shop, music, gate and combat changes used another 2,133.
The latest controls, progression, resale quotes, shop stock and stat
help use a further 428 bytes after the text cleanup. The [balance changes](balance.md)
use another 2,194 bytes in these regions. Full rarity colors and the
new camera layout use a further 495 bytes.

- A loop clears the black playfield edges at startup. Another stamps
  Daemon one column at a time. Together they recovered 135 bytes.
  Moving the damage and shop tables into the space before the copy
  routine leaves a larger continuous block for gameplay code.
- The HUD stores each skill name once. Messages omit trailing spaces,
  and the assembler calculates each width. Equipment slots and shop rows
  share item names with the inspection panel. One four-digit formatter
  serves XP and prices.
- The original hardware scrolling pass reduced the copy to 1,392 bytes
  from $2000 through $256f including alignment. The [row tables](../src/engine/pan-rows.asm)
  occupy the former palette page. The old unrolled copy alone
  occupied 7,165 bytes. Grouping the map and loot code immediately after
  it also recovers a small alignment gap and the 288 bytes at `$3c00`
  that only scripted tests use to publish results.
- The interactive build omits unused demo setup, placeholder art tables
  and scripted results handling. Live frame timing remains enabled.
  Shared zero-page addresses are declared before their first use so
  ACME can emit shorter instructions.
- The SID player computes its fades from the note index. The bulbs use
  their live health and mana scales, so the old fixed scale is gone.

### Items and progression

[Character advancement](../src/engine/progression.asm) stores four base
attributes and the current draft separately from the derived gear stats.
It shares the existing panel and mouse routines. The final arena uses
the existing world and monster storage. Shortening the campaign from
64 floors to 16 originally changed just a comparison. The XP and elite
tables now allocate four bytes per dungeon floor.

New items that share an equipment class and artwork are cheaper than
new classes. The 11 equipment and 16 bag slots each store type and rarity
in one byte and level in another. A 2x2 floor item stores all three in
its four world bytes. The left half of each row encodes type and
the right half encodes rarity. Low bits carry the item level. The
[floor renderer](../src/engine/floor-art.asm) combines each pair to
draw two inventory glyphs in one color. When an actor covers the
other half, it reads the matching byte from beneath the actor.
This uses the existing [item records](../src/engine/loot.asm)
without imposing a separate limit on dropped items. See
[equipment and treasure](equipment.md) for the current rules.

### Other resident data

The first four underlay planes still hold 256 entries each. The remaining
five use 32 entries each because at most one 3x3 monster occurs per group
of eight IDs. This releases 1,120 bytes for inspection routines.
The game copies tints and power labels to $0300 and $0700 from the
initial world area before generating the first floor. The regression
guards the final 75 bytes below $cd00.

The game removed a 2,048-byte half-step font and a 1,024-byte vertical
pair table. The paused map now shares $6000 with the camera strip.
Enemy phase and flash data occupy $cd00 and $ce00. The panel labels
fit at $cf00 because the icons now live permanently in the game font.

### Character budget

| Codes | Use |
| --- | --- |
| 0-63 | Empty floor and panel alphabet |
| 64-83 | Item icons and frames |
| 84-96 | Daemon, first 13 cells |
| 97-127 | World artwork, including seven stair quadrants and two map symbols |
| 128-135 | Arms of the character outline |
| 136 | Lower-right down stair quadrant |
| 137-139 | Larger coin piles |
| 140-151 | Unused by artwork. The camera uses $4c60-$4cbc as temporary character data. |
| 152-167 | Two 64-byte shot sprites at $4cc0 and $4d00 |
| 168-183 | Live 2x2 gate and three animation frames |
| 184-193 | Head, shoulders, torso and feet of the character outline |
| 194 | Dotted empty slots |
| 195 | Daemon, cell 14 |
| 196-235 | Ten 2x2 equipment icons |
| 236-237 | Daemon, cells 15 and 16 |
| 238 | Animated fire |
| 239 | Spare |
| 240-255 | Attack poses |

The boss
uses a single set of red tiles unique to floor 16. Future art can
share these slots on other floors if generation installs the correct
glyphs on each visit. Three extra projectile pictures occupy the
192 bytes at $7340-$73ff.

### Planning estimates

Keep new work within a single PRG. The following estimates compete
for the same free space. They assume reuse of the current glyphs,
collision rules, camera and AI.

| Possible addition | Approximate cost | What limits it |
| --- | ---: | --- |
| Variant of an existing skill | 100-250 bytes | Six mouse slots and the projectile budget |
| Monster tactic | 100-300 bytes | Separate AI and artwork need more space |
| Additional ordinary floor | At least 69 bytes plus rules and tables | The current save record and campaign assume 15 ordinary floors |
| Room layout | Several hundred bytes | Door rules and navigability tests |

The 1,882-byte gap sits under KERNAL ROM. Keep disk transfer routines
outside it because the ROM is visible during a transfer. Another 299
bytes sit behind I/O, so anything there must tolerate
bank switching. The playfield uses 256 character codes, seven effect
sprites, one pointer and sixteen logical missiles. Retest timings after
changing any of these limits.

## Next extensions

[Town portals](../src/engine/portal.asm) reuse the shop suspension
path and keep the entire active floor in RAM. A walkable town would
need a second small scene or a regenerated town map. Random item stats
would need instance records alongside the current type, rarity and level.
