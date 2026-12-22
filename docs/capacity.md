# Content budget with hardware scrolling

These are planning estimates for the assembly game. Counts for new skills,
monsters and terrain styles are alternatives competing for the same space.
A new skill using an existing shot pattern is considerably cheaper than
one needing its own animation, collision rule and AI.

## Resident game

Both playable builds have **1,613 bytes free** across the regions below.
The largest block is **525 consecutive bytes at `$40eb-$42f7`**. Add new
resident code and data just before `resident_end` in
[anchors.asm](../src/engine/anchors.asm). ACME checks that the next byte
does not cross into the HUD matrix. The VICE checks fill the gap with a
known byte and verify it after the run.

Run `python tools/stress.py --tier dungeon --play --build-only --model both`
to measure a new build. Each `build/walk/<model>/memory.json` lists the
first unused address, exclusive upper limit and byte count from the
ACME symbols. This count excludes the 16 KiB live dungeon, the 2 KiB
shared by camera and map, RAM behind I/O and small gaps elsewhere.
The PRG includes padding between fixed addresses, so file size alone
cannot tell us how much room remains for gameplay.

| End label | First unused address | Next region | Bytes |
| --- | ---: | ---: | ---: |
| adventure_end | $1fc9 | $2000 | 55 |
| resident_end | $40eb | $42f8 | 525 |
| hover_end | $5fa3 | $6000 | 93 |
| panels_end | $6f40 | $7000 | 192 |
| effects_end | $7400 | $7400 | 0 |
| music_end | $779a | $77c0 | 38 |
| depth_end | $cca8 | $cd00 | 88 |
| panel_data_end | $cf9a | $d000 | 102 |
| trade_end | $e80d | $e900 | 243 |
| panel_keys_end | $ee90 | $ef00 | 112 |
| options_end | $f3ac | $f400 | 84 |
| tips_end | $fcaf | $fd00 | 81 |
| **Total** | | | **1,613** |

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
  Cindermaw one column at a time. Together they recovered 135 bytes.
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
guards the final 88 bytes below $cd00.

The game removed a 2,048-byte half-step font and a 1,024-byte vertical
pair table. The paused map now shares $6000 with the camera strip.
Enemy phase and flash data occupy $cd00 and $ce00. The panel labels
fit at $cf00 because the icons now live permanently in the game font.

### Character budget

| Codes | Use |
| --- | --- |
| 0-63 | Empty floor and panel alphabet |
| 64-83 | Item icons and frames |
| 84-96 | Cindermaw, first 13 cells |
| 97-127 | World artwork, including seven stair quadrants and two map symbols |
| 128-135 | Arms of the character outline |
| 136 | Lower-right down stair quadrant |
| 137-139 | Larger coin piles |
| 140-151 | Unused by artwork. The camera uses $4c60-$4cbc as temporary character data. |
| 152-167 | Spare |
| 168-183 | Live 2x2 gate and three animation frames |
| 184-193 | Head, shoulders, torso and feet of the character outline |
| 194 | Dotted empty slots |
| 195 | Cindermaw, cell 14 |
| 196-235 | Ten 2x2 equipment icons |
| 236-237 | Cindermaw, cells 15 and 16 |
| 238 | Animated fire |
| 239 | Spare |
| 240-255 | Attack poses |

The boss
uses a single set of red tiles unique to floor 16. Future art can
share these slots on other floors if generation installs the correct
glyphs on each visit. Three extra projectile pictures occupy the
192 bytes at $7340-$73ff.

### Planning estimates

The estimates below are incremental. The game already uses 24 creature
regular types and a boss across 16 floors. It keeps one active species per footprint size,
replacing their artwork and tactics between floors.

| Feature | Without another load | With one standard D64 and a loader |
| --- | --- | --- |
| New skills | 1 to 3 variants of current patterns. Keep six active slots and add selection or replacement. | 12 to 24 distributed across loadouts, with six active at once. |
| New monster kinds | A few variants with shared AI. Expanding beyond eight families needs revised page selection. | 12 to 24 across themed rosters, loading only the relevant pictures and behavior for a level. |
| Simultaneous monsters | 255, already populated. ID 0 belongs to the player. | Still 255 with this engine. |
| Levels | 16 floors with one live dungeon and the paused shop. More floors can reuse the existing combinations. | Dozens of generated floors, or roughly four complete uncompressed dungeon snapshots if most of the remaining disk were used for state. |
| Additional map styles | One modest variation on the current carver, reusing the wall glyphs. | Roughly 4 to 8 themed sets of art, rules and encounter data. |

### How to read the estimates

For a small resident extension, allow about 100 to 250 bytes per pattern
variation, 100 to 300 per AI variation and a few hundred for a different
door or room rule. These figures assume reused art and compact tables.
The current renderer has 256 character codes in the playfield font, seven projectile
sprites plus the pointer, and sixteen logical missiles. Changing those
limits requires engineering and fresh timing measurements. Additional
enemy types need a type field distinct from footprint size.

The current PRG is 63,373 bytes. The [Commodore 1541 manual](https://s3.amazonaws.com/com.c64os.resources/weblog/sd2iecdocumentation/manuals/1541_Users_Guide.pdf#page=9)
lists 664 free blocks and 168,656 sequential bytes. At 254 data bytes per
block the PRG occupies 250 blocks. The remaining 414 provide **105,156
bytes** before a loader, file rounding or saves. One possible disk budget
would reserve 10 KB for loading and tables, 60 KB for six themed packs of
about 10 KB each, 15 KB for spell and enemy definitions, and the balance
for saved changes. A complete snapshot needs at least the 16 KB world,
roughly 3 KB of creature state and underlays, discovery and other state.
A seed plus a log of collected items, slain enemies and changes is cheaper.

The current PRG runs from RAM under BASIC, I/O and KERNAL ROM. A disk
version needs a loading path that safely handles those banks and preserves
live state. The disk estimates assume loads in town or between floors and
a fixed RAM region for swappable content. No disk loading occurs during
the present game. Disk capacity does not improve the CPU or raster budget.

## Next extensions

[Town portals](../src/engine/portal.asm) reuse the shop suspension
path and keep the entire active floor in RAM. A walkable town would
need a second small scene or a regenerated town map. Random item stats
would need instance records alongside the current type, rarity and level.
