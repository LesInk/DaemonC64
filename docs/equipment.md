# Equipment and treasure

Hover over equipment on the ground, in the shop, in your inventory or
on your character. The top line gives the rarity and name. The next
line shows the base stat first, followed by the bonuses. Look for the
level beside the stats or beside the name on a mythic item. The dungeon
uses **L01** through **L32**. In town, the same indicator reads **LEVEL 1**
through **LEVEL 32**. A third line shows any power and the shop price.
Move away to restore the covered playfield.
Inspecting the ground leaves combat running.

![Nyx's Sword equipped on the left with its damage, attributes and Leech power above the character sheet and inventory.](images/item-inspection.png)

Here, Nyx's Sword adds 2 melee damage and 4 points each to STR, INT
and DEX. The third line shows Leech, which restores 1 HP on a melee hit.

## Using the two sheets

Press **C** for equipment and **I** for the 16-slot bag. Both pause play.
Each icon is two characters wide and two high. Dots mark free spaces on
both sheets. Hover over a dotted equipment slot to identify it. In town,
**C** switches between the counter and the figure. The bag stays open.

| Row | Far left | Left | Center | Right | Far right |
| --- | --- | --- | --- | --- | --- |
| Head | | | Helmet | Amulet | |
| Chest | Sword | Shield | Armor | | Crossbow |
| Waist | | Ring 1 | Belt | Ring 2 | |
| Legs | | | Leggings | | |
| Feet | | | Shoes | | |

Open both sheets to equip or swap. Click the source and then the destination.
Right-click cancels. With one sheet open, click an empty patch of the
exposed floor to drop the selected item. All equipment needs a clear
2x2 patch. A colored chest on the floor holds one item. Hover over any
quarter to identify it. The item keeps its level, rarity and powers
through pickup, swapping and dropping.

## Rarity and names

| Tier | Color | Extra bonuses | Name and power |
| --- | --- | ---: | --- |
| Common | Gray | 0 | Base item only |
| Uncommon | White | 1 | An adjective describes the first bonus |
| Epic | Blue | 2 | Adds an "of" suffix for the second bonus |
| Rare | Yellow | 3 | Adds an adverb for the third bonus |
| Legendary | Orange | 3 | Rare naming and a 32-point ward |
| Mythic | Purple | 4 | Maji's set, +4 to all four attributes and a 40-point ward |
| Unique | Brown | 3 | A named relic with a power specific to its type |

The type and tier select one of 70 fixed templates. For example, a
**Rare Wildly Stout Amulet of Fire** gives CON +2 as its base, then
CON +4, fire resistance +1 and STR +4. **Mythic Maji's Crossbow**
gives ranged damage +2, all four attribute bonuses and the ward.
The table gives starting values. Dungeon generation rolls sword and
shield tiers. Monsters can drop any of the ten kinds.

## Item levels and prices

The shop matches your character level. Found equipment uses the lower
of your level and twice the floor number. A level 20 knight can find
level 6 gear on floor 3 and level 20 gear on floor 10. The cap is 32.
Existing gear keeps the level it had when it appeared.

| Item level | Extra points per base stat and bonus | Legendary / mythic ward | Shop stock |
| --- | ---: | --- | --- |
| 1-8 | 0 | 32 / 40 HP | Common |
| 9-16 | 1 | 40 / 48 HP | Uncommon |
| 17-24 | 2 | 48 / 56 HP | Epic |
| 25-32 | 3 | 56 / 64 HP | Rare |

The same extra points apply to Leech, Pierce, Siphon, Focus, Stone,
Frost and Grace. Haste subtracts that many ticks after halving the mana
interval, with a minimum of two ticks. Brew and Stride keep their full
heal and double walking speed.

![A level 1 common sword with a yellow BUY 5 GOLD price below the stats](images/shop-price.png)

The yellow **BUY** price is what you pay. The **SELL** price is what
you receive for an item in your bag or on your character. Each rarity step
above common adds 16 gold to either price. Buying starts at 5 gold plus
2 per level above 1. Selling starts at 3 plus 1 per level above 1.
For example, a rare level 32 sword costs 115 and sells for 82.
**Shift-click** sells immediately in town.

### Rarity by floor

These weights apply when the game generates gear. Each row totals 32.
A high level on the knight changes the possible item level, while
dungeon depth determines how often the better tiers appear.

| Floors | Common | Uncommon | Epic | Rare | Legendary | Mythic | Unique |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1-2 | 23 | 7 | 2 | 0 | 0 | 0 | 0 |
| 3-4 | 20 | 8 | 3 | 1 | 0 | 0 | 0 |
| 5-6 | 16 | 9 | 5 | 2 | 0 | 0 | 0 |
| 7-8 | 12 | 10 | 6 | 3 | 1 | 0 | 0 |
| 9-10 | 9 | 9 | 7 | 5 | 2 | 0 | 0 |
| 11-12 | 6 | 8 | 8 | 6 | 3 | 1 | 0 |
| 13-14 | 4 | 7 | 8 | 7 | 4 | 1 | 1 |
| 15-16 | 2 | 6 | 8 | 8 | 4 | 2 | 2 |

## Leveling up

The XP bar under the skills has 18 segments. Small, medium and large
monsters give 1, 2 and 4 XP respectively when their death flash ends.
Every 18 XP grants a level and five permanent points. Excess XP carries
over. The current character level limit is 32, independent of dungeon depth.

![Level-up controls for STR, INT, DEX and CON](images/level-up.png)

Click **LEVEL UP** at the bottom of the character sheet. The number
beside **MAX** is three times your current character level. At level 2
you can raise each starting 4 to at most 6. Equipment adds its bonuses
after this cap. Use **-** to undo only points added in the current draft.
**OK** commits all five points together and recalculates combat ratings
and resource caps. Click **CANCEL**, press Esc or close with **C** to
discard the draft. Additional earned batches wait for another **LEVEL UP**.

## Character stats

The knight starts with 4 in each attribute, 20 HP and 100 MP.
Bonuses apply at each complete multiple of eight.

| Attribute | Effect per eight points |
| --- | --- |
| STR | +1 melee damage |
| INT | +1 spell damage, +4 maximum mana and two fewer ticks between mana pulses, down to four before Haste |
| DEX | +1 ranged damage |
| CON | +2 maximum health, +1 HP every four active seconds and +1 fire resistance |

MEL shows total melee damage. BOW and SPL are bonuses to the
[base skill damage](controls.md#powers). DEF reduces physical damage,
FIR reduces fire damage and REG is the health restored per pulse.
Ordinary armor and fire resistance leave at least one damage per hit.
The unique armor or shield can block an attack completely.

| Damage type | Attacks |
| --- | --- |
| Physical | Knight and monster melee, Bolt, Twin, enemy bullets |
| Fire | Fan, Diagonal, enemy fireballs, cones and ground fire |
| Arcane | Cross and Nova |

The first two skills use ranged bonuses. Skills 3 through 6 use spell
bonuses. Gear changes recalculate both resource caps and the bulb levels.
Q and E consume one bottle and restore half the corresponding maximum,
up to the cap. Removing equipment can lower the cap immediately.

## Powers

Small icons above the skill buttons represent active effects. Hover over
an icon to read its effect. The ward starts on the next active pulse,
lasts five seconds or until depleted and recharges every ten seconds.
Its icon appears while it can absorb damage. The strongest equipped ward
sets the capacity. Wards do not stack.

| Unique item | Starting base stat | Starting power |
| --- | --- | --- |
| Nyx's Sword | MEL +2 | Leech heals 1 HP on a successful melee strike |
| Sol's Crossbow | BOW +2 | Pierce adds 3 ranged damage |
| Echo's Ring | INT +2 | Siphon restores 1 MP on a projectile hit |
| Ora's Amulet | CON +2 | Focus restores an extra MP per mana pulse |
| Titan's Armor | DEF +1 | Stone reduces physical damage by one more point |
| Rime's Shield | DEF +1 | Frost reduces fire damage by two more points |
| Veda's Helmet | FIR +1 | Haste halves the mana recovery interval |
| Aeon's Leggings | STR +2 | Grace adds six ticks of protection after a hit |
| Iris's Belt | DEX +2 | Brew makes a health potion fill the bulb |
| Gale's Shoes | CON +2 | Stride allows a step every four active ticks |

Two Echo's Rings give both sets of stats and the stronger Siphon effect.

## Monster drops

Each death rolls once. Gold takes 50% of outcomes, gear takes 27%,
and health potions take the percentage below. The rest leave no drop.
The game tries the first cell under the monster and then nearby empty
cells. It skips the drop if none are available. Existing loot and stairs
are protected. Even the smallest monster needs a full 2x2 space to
drop gear. Gold and potions need only one cell.

| HP bottles carried | Small | Medium | Large |
| ---: | ---: | ---: | ---: |
| 4 | 1% | 5% | 10% |
| 3 | 1% | 6% | 10% |
| 2 | 1.5% | 7.5% | 10% |
| 1 | 1.5% | 8.5% | 10% |
| 0 | 2% | 10% | 10% |

Four coin pictures represent the 1-9, 10-99, 100-999 and 1,000+ bands.
Current stacks pay 1, 10, 100 or 1,000 respectively. Hover for the amount
or walk over the coins to collect them. A pickup message shows the amount
for half a second.

## Regression checks

Run `python tools/stress.py --tier dungeon --check-gear --model both`.
This accelerated VICE check uses the playable PRG. It presses C and
right Shift through the keyboard matrix and monitors every write to
an empty bag cell through six redraws. A transient dungeon tile or
blank in that slot fails the check. It also exercises each
rarity, hover text and row restoration, live swaps, dropped quadrants,
high-level gear, all ten classes from small monsters, blocked drops,
gold values, potion roll boundaries, fully equipped characters, power
icons, ward absorption and timing, and physical, fire and arcane hits.
It verifies XP rollover, the stat cap, refund limits, cancellation and
applying permanent stats through the level-up screen.
Screenshots and results go to `build/gear-check/<model>/`.
See [combat and timing](cavern-combat.md) for the normal-speed suite.

| VICE 3.8 gear check | Frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 2,314 | 13,446 | 14,726 | 13.86% | 0 | 0 |
| PAL | 2,214 | 13,580 | 14,860 | 24.40% | 0 | 0 |
