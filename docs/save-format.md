# CINDER05 save file format

DaemonC64 v0.05 and v0.06 both use **save format 1**. Drive 8 holds one
file, `CINDER05`. The `05` identifies the release that introduced saves.
Keep that filename when upgrading to v0.06. The loader reads the
format version from **file offset `$040E`**, immediately after the
signature at `$040D`. The only header at the start of the file is the
standard two-byte Commodore PRG load address.

See [Saving and loading](controls.md#saving-and-loading) for the controls.
The [annotated hex dump](examples/CINDER05-annotated.txt) shows all 1,282
bytes of a VICE 3.8 NTSC test save. The example values below come from
that file.

## File layout

All file offsets are zero-based hexadecimal and include the PRG header.
Both ends of each range are inclusive. Sizes are decimal bytes. The game
stores unsigned integers least significant byte first.

| File offset | Bytes | Contents |
| --- | ---: | --- |
| `$0000–$0001` | 2 | PRG load address, bytes `00 63` for `$6300` |
| `$0002–$040C` | 1,035 | [Dungeon history](#dungeon-history) for floors 1–15 |
| `$040D–$040E` | 2 | Signature `$C5` and format version `$01` |
| `$040F–$0425` | 23 | [Character and campaign](#character-and-campaign) |
| `$0426–$0429` | 4 | Unused |
| `$042A–$045F` | 54 | [Equipped items and backpack](#equipment-and-shop) |
| `$0460–$0461` | 2 | Unused |
| `$0462–$046C` | 11 | Shop stock |
| `$046D–$0471` | 5 | Unused |
| `$0472–$04FE` | 141 | [Dropped equipment](#dropped-equipment) |
| `$04FF` | 1 | Unused |
| `$0500–$0501` | 2 | [Checksum](#validation-and-checksum) |
| **Total** | **1,282** | **2-byte PRG header and 1,280-byte record** |

The [writer](../src/engine/save-game.asm) stages five pages at
`$6300–$67FF`. To convert an assembly address to a file offset,
subtract `$6300` and add 2. For example, `SAVE_META` is at `$6700`
in RAM and `$0402` in the file. Its first 11 bytes finish floor 15's
history. The writer clears all 12 unused bytes to zero.

## Dungeon history

The [floor records](../src/engine/history.asm) take 69 bytes each.
For floor `f` from 1 to 15, the first byte is at
`$0002 + (f - 1) × 69`. Offsets in this table are relative to that byte.

| Relative offset | Bytes | Meaning of a set bit |
| --- | ---: | --- |
| `$00–$1F` | 32 | Monster ID 1–255 was slain. ID 0 belongs to the knight. |
| `$20–$31` | 18 | The player visited this camera view on the 12 × 12 grid. |
| `$32–$43` | 18 | The player collected the supply at this room site. The entrance uses separate flags. |
| `$44` | 1 | The player collected an entrance supply. Masks `$10` and `$08` mark the two coins, `$02` the health potion and `$01` the mana potion. |

Each group of eight IDs starts with bit 7. For ID `n`, use byte
`n >> 3` of the relevant group and mask `$80 >> (n & 7)`.
In the example, `$20` at file offset `$0002` marks monster 2 as dead.
The `$80` at `$0022` records the first view.

The game restores the character in town. Descending rebuilds the saved
floor from the campaign seed, applies the flags and restores eligible
equipment. Surviving monsters return to their starting positions at full
health. Active shots, portals, fires and loose coins or potions dropped
by monsters disappear. Floor 16 has no history record. The entire final
encounter starts over. A live [town portal](controls.md#town-scrolls)
keeps the active floor in RAM and follows different rules.

## Character and campaign

The 23 bytes from floor through stock depth occupy consecutive bytes at
`$02-$18` in [zero page](../src/engine/zero-page.asm). The
[packer](../src/engine/pack-game.asm) copies them in the same order in
both directions. Their offsets in the version 1 file are unchanged.

| File offset | Field | Example bytes | Decoded value |
| --- | --- | --- | --- |
| `$040D` | Signature | `C5` | Required marker |
| `$040E` | Save format | `01` | Version 1 |
| `$040F` | Floor | `01` | 1 |
| `$0410` | Difficulty | `02` | Nightmare (0 Casual, 1 Normal, 2 Nightmare) |
| `$0411` | Selected power | `02` | Fan, key 3. Stored indices run from 0 to 5. |
| `$0412` | Town scrolls | `04` | 4 |
| `$0413–$0414` | Campaign seed | `13 42` | `$4213` |
| `$0415–$0417` | Gold | `EF FF 01` | 131,055 |
| `$0418–$0419` | Health and mana potions | `03 01` | 3 health, 1 mana |
| `$041A` | Character level | `0A` | 10 |
| `$041B–$041C` | XP toward next level | `2B 00` | 43 |
| `$041D` | Unspent level-ups | `02` | Two batches of five stat points |
| `$041E–$0421` | Permanent STR, INT, DEX, CON | `0E 0D 0C 0C` | 14, 13, 12, 12 |
| `$0422–$0423` | Current HP and mana | `14 64` | 20 HP, 100 mana |
| `$0424` | Campaign seed ready | `01` | Reuse the saved seed on descent |
| `$0425` | Floor used for shop stock | `01` | 1 |

The 24-bit wallet holds up to 16,777,215 gold. The game recalculates
equipment bonuses and derived stats from the permanent attributes and
worn items.

## Equipment and shop

| File offset | Bytes | Contents |
| --- | ---: | --- |
| `$042A–$0434` | 11 | Equipped item IDs |
| `$0435–$0444` | 16 | Backpack item IDs |
| `$0445–$044F` | 11 | Equipped item levels |
| `$0450–$045F` | 16 | Backpack item levels |
| `$0462–$046C` | 11 | Shop item IDs |

Each owned item uses two bytes in separate arrays. Read the same slot
index in the ID and level arrays. An ID of zero means empty. For an
occupied slot, add one to the stored level (0–31) to obtain the displayed
level (1–32). The [shop](../src/engine/economy.asm) derives the offer
level from the character level.

| Item ID bits | Meaning |
| --- | --- |
| 7 | Clear for equipment, backpack and shop. Set for a logged ground item. |
| 6–4 | Rarity from 0 to 6 in order of common, uncommon, epic, rare, legendary, mythic and unique |
| 3–0 | Type from 1 to 10 in order of sword, crossbow, ring, amulet, armor, shield, helmet, leggings, belt and shoes |

The [equipment and shop slots](../src/engine/belt.asm) follow type order
with two consecutive ring slots. The example backpack starts with `$52`
at `$0435` and `$09` at `$0450`. That gives rarity 5, type 2 and level
10, a **mythic crossbow**. The game derives [names, bonuses and powers](equipment.md)
from the item data.

## Dropped equipment

The [circular log](../src/engine/ground-log.asm) shares 28 entries across
floors 1–15. Each entry uses one byte at the same index in five arrays.

| File offset | Bytes | Contents |
| --- | ---: | --- |
| `$0472` | 1 | Next index to write, 0–27 |
| `$0473–$048E` | 28 | Floor, 1–15. Zero marks an inactive entry. |
| `$048F–$04AA` | 28 | X of the top-left cell, 0–126 |
| `$04AB–$04C6` | 28 | Y of the top-left cell, 0–126 |
| `$04C7–$04E2` | 28 | Item ID with bit 7 set |
| `$04E3–$04FE` | 28 | Item level minus one |

Entry 0 in the example has bytes `01 08 05 C6 08` across the arrays.
It restores a **level 9 legendary shield** on floor 1 at (8, 5).
Picking it up clears its floor byte. Ignore the other four bytes of an
inactive entry. The cursor wraps after index 27, so the next placement
can replace an older record. This limit applies only to returning to a
floor or loading a save. If the original 2 × 2 spot is occupied, the
game tries four adjacent spots and skips the item if all are blocked.

## Validation and checksum

The [reader](../src/engine/load-game.asm) reads a fixed-length record
into scratch RAM. Both **F5** and the confirmed **LOAD GAME** action
check the PRG address, exact file length and both checksum bytes.
The [validator](../src/engine/validate-save.asm) checks the signature,
format version, field ranges, slot types and active drop entries before
the game replaces the current campaign. Version 1 accepts only `$01`.
On failure, F5 stays at the title and the menu offers **RESUME** with
the current campaign intact.

Both sums start at zero. Process bytes `$0002–$04FF` in file order,
including unused bytes. Discard overflow after each addition.

```text
a = 0
b = 0
for each byte in the range:
    a = (a + byte) modulo 256
    b = (b + a) modulo 256
```

Store `a` at `$0500` and `b` at `$0501`. The example ends in `7D 2B`.
The header and the two stored sums are outside the calculation.

Run `python tools/check_saves.py` from the repository root for the
[isolated VICE tests](running-stress-tests.md). A separate compatibility
check changed the format byte to `$02` and recalculated both sums.
Both NTSC and PAL builds rejected that file.

## Returning to play after saving

The [save routine](../src/engine/save-game.asm) copies the 32 default
KERNAL vectors from ROM at `$FD30–$FD4F` to `$0314–$0333` before writing
to drive 8. The standard `RESTOR` call at `$FF8A` also writes back to the
source addresses. On the C64 those writes reach RAM under ROM. In
earlier builds that could damage the aiming routine and halt the CPU at
`$FD39` after a successful save. Aiming has moved to lower RAM. The
one-way copy still protects the entire free block beneath the KERNAL.

The title reader can use the normal KERNAL workspace. On leaving the
title, the game copies the 48 bytes at `$90-$BF` to `$5790-$57BF` and
reuses those zero-page addresses during play. Before a menu save or load,
the game suspends the raster interrupts, copies live zero page to
`$6000-$60FF`, and reinstates the KERNAL bytes. On return, it restores
the game variables before resuming play. The backup stays in memory
and the format 1 file layout is unchanged.

## Proposed future header

This is a design option for a later format. **Version 1 has one slot
and no character name.** Moving the signature would require a reader
that can distinguish the layouts and migrate older characters.

| Proposed field | Bytes |
| --- | ---: |
| PRG load address | 2 |
| ASCII identifier `DC64` | 4 |
| Save format version | 1 |
| Game major and minor versions | 2 |
| Save slot number | 1 |
| Record length | 2 |
| Reserved | 4 |
| **Total** | **16** |

Moving the existing two-byte signature and version pair to the front
and reclaiming the 12 unused bytes would fit this header in the current
file size. A separate character name would need additional space or a
revised layout. With names and multiple slots, a future load menu could
show the character, level, floor and difficulty before loading.
