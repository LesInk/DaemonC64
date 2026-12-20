# Content budget for the town and inventory build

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
| adventure_end | $1eb3 | $2000 | 333 |
| loot_end | $41ba | $4320 | 358 |
| generator_end | $5c3e | $6000 | 962 |
| panels_end | $6e59 | $7000 | 423 |
| panel_data_end | $cb92 | $cc00 | 110 |
| trade_end | $e863 | $e900 | 157 |
| options_end | $f37b | $f400 | 133 |
| **Total** | | | **2,476** |

The largest of those gaps is 962 bytes. Leave several hundred bytes for
fixes and measurement. Earlier versions held four pan fonts. The four-pixel
camera only needs its aligned and half-character phases. The generator
and panels now share the former font space. The map borrows the half-step
font while the camera is paused. The character sheets temporarily borrow
the low stationary glyphs and save them in the unused pan strip.

| Feature | Without another load | With one standard D64 and a loader |
| --- | --- | --- |
| New skills | 2 to 4 variants of current patterns. Keep six active slots and add selection or replacement. | 12 to 24 distributed across loadouts, with six active at once. |
| New monster kinds | 2 to 4 variants sharing silhouettes and AI. A new animated 3x3 would need a revised character allocation. | 12 to 24 across themed rosters, loading only the relevant pictures and behavior for a level. |
| Simultaneous monsters | 255, already populated. ID 0 belongs to the player. | Still 255 with this engine. |
| Levels | One live dungeon plus the paused shop. A depth counter and fresh seed could support dozens of successive floors without storing them. | Dozens of generated floors, or roughly four complete uncompressed dungeon snapshots if most of the remaining disk were used for state. |
| Additional map styles | One modest variation on the current carver, reusing the wall glyphs. | Roughly 4 to 8 themed sets of art, rules and encounter data. |

### How to read the estimates

For a small resident extension, allow about 100 to 250 bytes per pattern
variation, 100 to 300 per AI variation and a few hundred for a different
door or room rule. These figures assume reused art and compact tables.
The current renderer has 256 character codes per phase, seven projectile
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
roughly 4.5 KB of creature state and underlays, discovery and other state.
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
only the current type IDs. Reserve the open character rows under attack
and defense for page controls when there are more stats to show.
