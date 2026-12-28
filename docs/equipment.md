# Equipment and treasure

Hover over equipment on the ground, in the shop, in your inventory or
on your character. The top line gives the rarity and name. The next
line shows the base stat first, followed by the bonuses. Look for the
level beside the stats or beside the name on a mythic item. Both town and
dungeon views show **LEVEL 1** through **LEVEL 32**. The third line
shows any power on the left and the gold amount on the right.
**VAL** is the resale value. In town, **BUY** and **SELL** identify the trade.
Move away to restore the covered playfield.
Inspecting the ground leaves combat running.

![Nyx's Sword equipped on the left with its damage, attributes and Leech power above the character sheet and inventory.](images/item-inspection.png)

Here, Nyx's Sword adds 2 melee damage and 4 points each to STR, INT
and DEX. The third line shows Leech, which restores 1 HP on a melee hit.

## Using the two sheets

Look to the right of the item description for **EQ**. The number below
it gives the equipped item's level in its rarity color. Two dashes mean
the slot is empty. Rings favor an empty slot, then the lower rarity and
then the lower level. Compare the bonuses before trading a piece away.

An epic or better amulet cuts Mend's cost from 24 to 18 mana. An epic
or better shield extends Guard from one second to one and a half.
[Support spells](controls.md#powers) use two existing skill timers.

Press **C** for equipment and **I** for the 16-slot bag. Both pause play.
**Space** closes either or both sheets and cancels any pending swap.
Hover over a stat for an explanation on the top line.
Each icon is two characters wide and two high. Dots mark free spaces on
both sheets. Hover over a dotted equipment slot to identify it. In town,
**C** switches between the counter and the figure. **Space** returns to
the counter. The bag stays open.

| Row | Far left | Left | Center | Right | Far right |
| --- | --- | --- | --- | --- | --- |
| Head | | | Helmet | Amulet | |
| Chest | Sword | Shield | Armor | | Crossbow |
| Waist | | Ring 1 | Belt | Ring 2 | |
| Legs | | | Leggings | | |
| Feet | | | Shoes | | |

With both sheets open, right-click a bag item to equip it. The old item
returns to that bag slot, even when the bag is full. Rings prefer an empty
slot and replace ring 1 if both slots are occupied. To choose the slot,
left-click the item and then the destination. Right-click while carrying
an item to cancel. With one sheet open, click an empty patch of the
exposed floor to drop the selected item. All equipment needs a clear
2x2 patch. All four characters use the same artwork as the inventory
and the same [rarity color](#rarity-and-names) as the item name. A rare
shield is yellow across its entire outline. Hover over any quarter to
identify it. The item keeps its level, rarity and powers through pickup,
swapping and dropping.

![All ten equipment types on the dungeon floor with the resale value of a common sword.](images/floor-items.png)

## Rarity and names

| Tier | Color | Extra bonuses | Name and power |
| --- | --- | ---: | --- |
| Common | Gray | 0 | Base item only |
| Uncommon | White | 1 | An adjective describes the first bonus |
| Epic | Blue | 2 | Adds an "of" suffix for the second bonus |
| Rare | Yellow | 3 | Adds an adverb for the third bonus |
| Legendary | Orange | 3 | Rare naming and a 12-point ward |
| Mythic | Purple | 4 | Maji's set, +4 to all four attributes and a 16-point ward |
| Unique | Brown | 3 | A named relic with a power specific to its type |

The type and tier select one of 70 fixed templates. For example, a
**Rare Wildly Stout Amulet of Fire** gives CON +2 as its base, then
CON +4, fire resistance +1 and STR +4. **Mythic Maji's Crossbow**
gives ranged damage +2, all four attribute bonuses and the ward.
The table gives starting values. Loose equipment and monster drops can both be any of the ten kinds.
Two of the eight loose pickup rolls produce gear.

## Item levels and prices

The shop matches your character level. Found equipment uses the lower
of your level and twice the floor number. A level 20 knight can find
level 6 gear on floor 3 and level 20 gear on floor 10. The cap is 32.
Existing gear keeps the level it had when it appeared.

| Item level | Extra points per base stat and bonus | Legendary / mythic ward |
| --- | ---: | --- |
| 1-8 | 0 | 12 / 16 HP |
| 9-16 | 1 | 16 / 20 HP |
| 17-24 | 2 | 20 / 26 HP |
| 25-32 | 3 | 24 / 32 HP |

The same extra points apply to Leech, Pierce, Siphon, Focus, Stone,
Frost and Grace. Haste subtracts that many ticks after halving the mana
interval, with a minimum of two ticks. Brew and Stride keep their full
heal and double walking speed.

![A level 1 common sword with a yellow BUY 10 GOLD price below the stats](images/shop-price.png)

The shop rolls once when you visit from a different floor. Repeated
portals on the same floor keep the stock. Mythic and unique rolls become
legendary in town. Both potions cost twice the floor number. A scroll
costs four times the floor number minus one gold.
The sword on floor 1 is always common so you can afford one at the start.

The resale value starts at 1 gold for rings and belts, 2 for swords,
shields, leggings and shoes, 3 for crossbows, amulets and helmets, and
4 for armor. Add 2 gold per level above 1 and the tier bonus below.
Multiply this total by the last column to get the shop price.

| Tier | Sale bonus | Buy multiplier |
| --- | ---: | ---: |
| Common | 0 | 5x |
| Uncommon | 5 | 6x |
| Epic | 14 | 7x |
| Rare | 30 | 8x |
| Legendary | 60 | 9x |
| Mythic | 110 | 10x |
| Unique | 180 | 10x |

A rare level 32 sword sells for 94 gold and costs 752 gold to buy.
Unique level 32 armor sells for 246 gold. The last two buy multipliers apply only to staged test stock.
**Shift-click** sells immediately in town.

### Rarity by floor

These weights apply when the game generates gear. Each row totals 128.
A high level on the knight changes the possible item level, while
dungeon depth determines how often the better tiers appear.

| Floors | Common | Uncommon | Epic | Rare | Legendary | Mythic | Unique |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1-2 | 92 | 28 | 8 | 0 | 0 | 0 | 0 |
| 3-4 | 80 | 32 | 12 | 4 | 0 | 0 | 0 |
| 5-6 | 64 | 36 | 20 | 8 | 0 | 0 | 0 |
| 7-8 | 48 | 40 | 24 | 12 | 4 | 0 | 0 |
| 9-10 | 36 | 36 | 28 | 20 | 8 | 0 | 0 |
| 11-12 | 30 | 32 | 34 | 26 | 4 | 2 | 0 |
| 13-14 | 18 | 30 | 41 | 32 | 4 | 2 | 1 |
| 15-16 | 10 | 26 | 41 | 39 | 8 | 3 | 1 |

## Leveling up

The XP bar under the skills has 18 segments. Each segment is one
eighteenth of the current target. Small, medium and large monsters on
floor 1 grant 1, 2 and 4 XP when their death flash ends. Each award increases
linearly with depth, rounded to the nearest point. On floor 15 they grant
10, 21 and 40 XP. Elites earn triple the normal award for their size.
A single kill can carry XP across multiple levels.

Each level grants five permanent points. The XP needed for the next
level is `round(54 * 1.15^(level - 1))`. Progress carries over, and
the character sheet shows your XP and target up to level 32.

| Current level | XP to next level |
| ---: | ---: |
| 1 | 54 |
| 2 | 62 |
| 5 | 94 |
| 10 | 190 |
| 20 | 769 |
| 31 | 3,575 |

![Level-up controls for STR, INT, DEX and CON](images/level-up.png)

Click the flashing boxed **+** beside the XP bar or choose **LEVEL UP**
at the bottom of the character sheet. The number
beside **MAX** is three times your current character level. At level 2
you can raise each starting 4 to at most 6. Equipment adds its bonuses
after this cap. Use **-** to undo only points added in the current draft.
**OK** commits all five points together and recalculates combat ratings
and resource caps. Click **CANCEL**, press Esc or close with **C** or **Space** to
discard the draft. Additional earned batches wait for another **LEVEL UP**.

## Character stats

The knight starts with 4 in each attribute, 20 HP and 100 MP.
Bonuses apply at each complete multiple of eight.

| Attribute | Effect per eight points |
| --- | --- |
| STR | +1 melee damage |
| INT | +1 spell damage, +4 maximum mana and about 40 ms less between mana pulses |
| DEX | +1 ranged damage |
| CON | +2 maximum health, +1 HP every four active seconds and +1 fire resistance |

Before Haste, each mana pulse starts half a second apart. For every
eight INT, subtract two ticks on PAL. On NTSC subtract two ticks for
the first step, then three for the second, repeating that pattern. The
minimum is four ticks on PAL or five on NTSC. For example, 64 INT
gives a pulse every 9 PAL ticks or 10 NTSC ticks.

MEL shows total melee damage. BOW and SPL are bonuses to the
[base skill damage](controls.md#powers). DEF reduces physical damage,
FIR reduces fire damage and REG is the health restored per pulse.
Armor and Stone together reduce physical damage by at most 60%.
Fire resistance and the shield's Frost power together reduce fire damage
by at most 70%. Round the remaining damage up before applying the ward.
Taking HP damage restarts the regeneration count.

| Damage type | Attacks |
| --- | --- |
| Physical | Knight and monster melee, Bolt, Twin, enemy bullets |
| Fire | Fan, enemy fireballs, cones and ground fire |
| Arcane | Cross, Frost and Nova |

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

Any equipped shield charges a single **block** in 16 half-second pulses
of active play, about eight seconds. Hover over the shield icon for
**BLOCK READY 8S**. A physical hit consumes the block before it can
drain a ward or hurt the knight. Fire passes through. A hit during
Cross or post-hit protection leaves the block ready. Removing the
shield, accepting defeat or restarting clears the charge.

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

Elites always roll equipment, at least uncommon and at least epic from
floor 9 onward. A blocked 2x2 drop can still fail.

Each ordinary death rolls once. Gold takes 50% of outcomes, gear takes 27%,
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
for half a second. For an ordinary gold drop, take the roll from 0 to
99, add two for each floor after the first and five for each size step
above small. Scores of 89, 111 and 137 unlock the larger stacks.
Only a large monster on floor 15 or 16 can reach 1,000.

## Regression checks

The test drives the R and F keyboard switches, checks both equipment
bonuses and the shared timers, and verifies incoming damage in all three
modes. A pickup also retires the matching equipment record from floor history.

Run `python tools/stress.py --tier dungeon --check-gear --model both`.
This accelerated VICE check uses the playable PRG. It exercises Space, C and
both Shift keys through the keyboard matrix and monitors every write to
an empty bag cell through six redraws. A transient dungeon tile or
blank in that slot fails the check. It checks the buy and sell quotes for
all 70 templates at level 32 and a purchase across the 65,536 gold
boundary. It also exercises each
rarity, hover text and row restoration, live swaps, dropped quadrants,
high-level gear, all ten classes from small monsters, blocked drops,
gold values, potion roll boundaries, fully equipped characters, power
icons, ward absorption and timing, and physical, fire and arcane hits.
All 70 combinations of class and rarity are checked against the actual
screen and color RAM. The suite checks generated gear, inventory drops
and monster drops. It covers both sides with the knight and all three
monster sizes, then walks a goblin across a shield to check restoration.
The suite checks shield timing and consumption, mitigation limits, the
minimum elite loot tier, a natural mythic roll and a triple XP award
that crosses two thresholds.
On empty ground it presses the mouse button before and during the right
Shift scan. A plain click must move the knight without spending mana or
firing. Holding either Shift key must fire in place. It also checks
icon pixels, stat help,
XP rollover through the level cap, the stat cap, refund limits, cancellation and
applying permanent stats through the level-up screen.
After equipping a complete set, the test checks both resource scales
and every bitmap byte in the 25 liquid rows. It reverses a partial
refill, fills both bulbs and holds them half full to test idle drawing.
Screenshots and results go to `build/gear-check/<model>/`.
See [combat and timing](cavern-combat.md) for the normal-speed suite.

| VICE 3.8 gear check | Frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 3,704 | 12,679 | 13,959 | 18.34% | 0 | 0 |
| PAL | 3,529 | 12,673 | 13,953 | 29.01% | 0 | 0 |
