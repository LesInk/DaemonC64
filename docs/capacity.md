# Content budget with hardware scrolling

These are planning estimates for the assembly game. Counts for new skills,
monsters and terrain styles are alternatives competing for the same space.
A new skill using an existing shot pattern is considerably cheaper than
one needing its own animation, collision rule and AI.

## Resident game

The current NTSC and PAL builds each have **147 bytes free** across 16 regions.
The largest block is **68 bytes at `$dfbc-$dfff`**. ACME checks each
boundary. The gameplay tests also fill the gaps after `resident_end` and
`depth_end` with a known value and verify both at the end of the run.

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
| drum_end | $0e4e | $0e4e | 0 |
| adventure_end | $1ffb | $2000 | 5 |
| resident_end | $42f5 | $42f8 | 3 |
| hover_end | $5ff5 | $6000 | 11 |
| panels_end | $6ff2 | $7000 | 14 |
| effects_end | $7400 | $7400 | 0 |
| music_end | $77ba | $77c0 | 6 |
| depth_end | $ccfb | $cd00 | 5 |
| panel_data_end | $d000 | $d000 | 0 |
| combat_end | $dfbc | $e000 | 68 |
| trade_end | $e8fb | $e900 | 5 |
| panel_keys_end | $eefd | $ef00 | 3 |
| options_end | $f3fc | $f400 | 4 |
| tips_end | $fcf5 | $fd00 | 11 |
| score_end | $fff5 | $fffa | 5 |
| **Total** | | | **147** |

The playable game runs its one-time reset and startup routines at
`$8600` in the future dungeon buffer. The title menu also uses
`$9000-$9bff`. The first dungeon can overwrite both areas. Restarting
a campaign goes through `init_campaign`, which stays resident.

Moving those routines freed 172 bytes for the new [battle theme](cavern-combat.md#music).
The melody occupies 71 bytes at `$0923`. The [drum routine](../src/engine/battle.asm)
uses 94 bytes at `$0df0`. Both fit without shifting the raster interrupt
or the frame loop. The drum pattern, victory sequence and drum settings
occupy `$ff8c-$fff4`, leaving five bytes before the vectors.

Lowering the two leads costs 32 bytes. Original uses 22 bytes for
eleven additional pitch words so the bass and other dungeon tracks
can keep their tuning. Daemon Battle needs five more pitch words
(10 bytes) in the table it shares with town and victory. The complete
game fits in one 63,478-byte PRG for either video standard.

After setup, the [save validator](../src/engine/validate-save.asm) reuses
`$0810-$090f` in the retired initialization code. This keeps F5 and
in-game loading in one PRG. Saving and loading share a table of field
addresses and the same five pages of scratch RAM.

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
- The [scrolling copy](../src/engine/pan-copy.asm) takes 1,392 bytes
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
guards the final 66 bytes below $cd00.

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

Most new routines would need to share code or span multiple free regions.
Of the free bytes, 68 sit behind I/O, so anything there must tolerate
bank switching. The playfield uses 256 character codes, seven effect
sprites, one pointer and sixteen logical missiles. Retest timings after
changing any of these limits.

## Next extensions

[Town portals](../src/engine/portal.asm) reuse the shop suspension
path and keep the entire active floor in RAM. A walkable town would
need a second small scene or a regenerated town map. Random item stats
would need instance records alongside the current type, rarity and level.
