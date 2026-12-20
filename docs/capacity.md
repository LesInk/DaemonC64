# Content budget with hardware scrolling

These are planning estimates for the assembly game. Counts for new skills,
monsters and terrain styles are alternatives competing for the same space.
A new skill using an existing shot pattern is considerably cheaper than
one needing its own animation, collision rule and AI.

## Resident game

The ACME labels in `build/walk/<model>/stress.labels` give the following
spare bytes at the ends of the main code and data regions. The two models
currently agree. Small scraps elsewhere, including code behind I/O, are
excluded. The 16 KB live dungeon and 2 KB frozen camera strip are occupied
at runtime even though much of each region is zero or repeated in the PRG.

| End label | First unused address | Next region | Bytes |
| --- | ---: | ---: | ---: |
| adventure_end | $1f63 | $2000 | 157 |
| loot_end | $41cf | $42f8 | 297 |
| hover_end | $5f02 | $6000 | 254 |
| panels_end | $6f17 | $7000 | 233 |
| effects_end | $7350 | $7400 | 176 |
| depth_end | $cc86 | $cd00 | 122 |
| panel_data_end | $cff2 | $d000 | 14 |
| trade_end | $e7cf | $e900 | 305 |
| options_end | $f3ad | $f400 | 83 |
| tips_end | $fc47 | $fd00 | 185 |
| **Total** | | | **1,826** |

Hardware scrolling raised the budget from 2,476 bytes at v0.01 to
6,040 bytes. Adding the 64 floors left 2,669 bytes at v0.02. The current
equipment build shares the header alphabet with the game font and
uses the former header and unused benchmark space for stats and effects.
The first four underlay planes still hold 256 entries each. The remaining
five use 32 entries each because at most one 3x3 monster occurs per group
of eight IDs. This releases 1,120 bytes for inspection routines.
The game copies tints and power labels to $0300 and $0700 from the
initial world area before generating the first floor. The regression
guards the final 122 bytes below $cd00.

The game removed a 2,048-byte half-step font and a 1,024-byte vertical
pair table. The paused map now shares $6000 with the camera strip.
Enemy phase and flash data occupy $cd00 and $ce00. The panel labels
fit at $cf00 because the icons now live permanently in the game font.

### Character budget

| Codes | Use |
| --- | --- |
| 0-63 | Empty floor and panel alphabet |
| 64-83 | Item icons and frames |
| 84-96 | Available (13) |
| 97-136 | World artwork, including separately colored item markers |
| 137-139 | Larger coin piles |
| 140-193 | Colored swords, shields and satchels |
| 194 | Dotted bag background |
| 195 | Available (1) |
| 196-235 | Ten 2x2 equipment icons |
| 236-239 | Available (4) |
| 240-255 | Attack poses |

The 18 free character codes provide 144 bytes for artwork inside the
existing font. They are separate from the 1,826 bytes above.

### Planning estimates

The estimates below are incremental. The game already uses 24 creature
types across 64 floors. It keeps one active species per footprint size,
replacing their artwork and tactics between floors.

| Feature | Without another load | With one standard D64 and a loader |
| --- | --- | --- |
| New skills | 1 to 3 variants of current patterns. Keep six active slots and add selection or replacement. | 12 to 24 distributed across loadouts, with six active at once. |
| New monster kinds | A few variants with shared AI. Expanding beyond eight families needs revised page selection. | 12 to 24 across themed rosters, loading only the relevant pictures and behavior for a level. |
| Simultaneous monsters | 255, already populated. ID 0 belongs to the player. | Still 255 with this engine. |
| Levels | 64 floors with one live dungeon and the paused shop. More floors can reuse the existing combinations. | Dozens of generated floors, or roughly four complete uncompressed dungeon snapshots if most of the remaining disk were used for state. |
| Additional map styles | One modest variation on the current carver, reusing the wall glyphs. | Roughly 4 to 8 themed sets of art, rules and encounter data. |

### How to read the estimates

For a small resident extension, allow about 100 to 250 bytes per pattern
variation, 100 to 300 per AI variation and a few hundred for a different
door or room rule. These figures assume reused art and compact tables.
The current renderer has 256 character codes in the playfield font, seven projectile
sprites plus the pointer, and sixteen logical missiles. Changing those
limits requires engineering and fresh timing measurements. Additional
enemy types need a type field distinct from footprint size.

The current PRG is 63,392 bytes. The [Commodore 1541 manual](https://s3.amazonaws.com/com.c64os.resources/weblog/sd2iecdocumentation/manuals/1541_Users_Guide.pdf#page=9)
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

Keep town separate from dungeon state. A future teleport scroll can record
the return cell and floor seed, animate one blue portal endpoint and reuse
the shop suspension path. Consume the connection on returning to the
dungeon. A walkable town would need a second small scene or a regenerated
town map. Random item stats will also need instance records instead of
the current packed type and rarity byte.
