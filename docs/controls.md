# Controls

## Play cavern combat

On Windows, open **DaemonC64** from Start after [installation](../installer/README.md).
In [v0.08](release-0.08.md), fullscreen play captures the mouse automatically
once the game has keyboard focus. If it opens in the background, select
VICE with **Alt+Tab** or its taskbar button. **DaemonC64 (Windowed)** starts
with the mouse free. Press **Alt+M** to capture it or release it again.

For a source build, run `python tools/stress.py --tier dungeon --play` for NTSC or append
`--model pal`. The launcher uses VICE 3.8 with sound and a proportional
Commodore 1351 on port 1. **Alt+M**
releases or recaptures the host mouse with the standard GTK3 VICE shortcuts.

[Version 0.06](release-0.06.md) adds the main menu, in-game **LOAD GAME**,
**SELL ALL**, quick equip and a flashing **+** for unspent points.

The title shows the game version on the right, across from **ESC MENU**.
A white crosshair with a dark outline appears over the flames. Press **F3** to cycle through the three difficulties.
If the difficulty stays the same, use **Alt+Tab** to select VICE and try
again. If F3 works but the crosshair stays still, move the pointer inside
the game and press **Alt+M** once. **Alt+D** toggles fullscreen.
See [Windows startup help](../installer/README.md#check-the-controls).
**Return** or a left click starts a new game. **F5** restores a save.
Press **Esc** for volume, music, smooth scrolling, **NEW GAME** or
**EXIT VICE**. Press **Esc** again to return to the title. The title menu
omits **SAVE GAME** and **LOAD GAME** because no campaign is active.

![The title menu with volume, music, scrolling, new game, back and exit controls](images/title-settings.png)

**EXIT VICE** asks for confirmation and quits without saving. Both the
source launcher and the Windows launcher built from this source enable
`-debugcart` in VICE 3.8. If you open the PRG yourself, supply that flag
or quit with **Alt+Q**. A real C64 has no emulator to close.

| Difficulty | Monster HP | Incoming damage after armor | Gold lost on defeat |
| --- | ---: | ---: | ---: |
| Casual | -25% | -25% | None |
| Normal (default) | Standard | Standard | 10% |
| Nightmare | +25% | +50% | 25% |

The game rounds each adjustment down to whole points. Daemon keeps
160 HP per phase. His guards use the selected difficulty.

**Start in town** with 20 gold. Hover over an item to see its level and
the price in yellow. The starting sword costs **10 gold** and sells for
**2 gold**. **VAL** in the dungeon shows the same amount as **SELL**
in town. Click a shop row to buy.
On floor 1 potions cost 2 and scrolls cost 3. Multiply the current floor by 2 for a potion or by 4 and subtract 1 for a scroll.
[Prices rise with item level and rarity](equipment.md#item-levels-and-prices).

- Press **C** to swap the counter for your equipment, then **C** to return.
  The bag stays open. Click an item and its destination to equip or unequip.
- **Shift-click** an item to sell it immediately, including equipped gear in
  town. To sell every item in the bag, click **SELL ALL** and confirm
  with **YES SELL ALL**. This keeps equipped gear, potions and scrolls.
  Choose **NO / CANCEL** or press **Esc** to keep everything.
- Hover over the six powers for mana, base damage per shot, shot count and
  special effects. Click a power or press **1** through **6** to select it.
  Combat stays paused.

Click **DESCEND** at the counter to enter floor 1. Allow about five seconds to
build each floor. The playfield stays black while **GENERATING ...** is visible. The header shows the floor and room style. **FL** beside the minimap keeps the two-digit floor visible while you inspect an item.

![Shop counter and inventory with the Cross skill selected and its guard effect shown above](images/shop.png)

**Move to start.** On each floor and after a shopping trip, the first
successful step resumes play. You can aim, inspect gear and select a
skill safely before moving. Clicking a monster will not start a fight.

Step on any corner of the 2x2 stairs. Dark blue takes you down and
light blue takes you up.
Floor 1 leads up to the shop. Returning from the shop resumes the same
floor. Between dungeon floors you keep your character and inventory.
[Floor records](depths.md) preserve kills, discovery and collected room supplies.
Survivors return to their original positions with full health.

| Input | Action |
| --- | --- |
| **W A S D** | Step north, west, south or east. Cancels automatic movement. |
| **Left-click** a monster | Fire the selected power. Hold for repeated shots. If you lack the mana and the monster is adjacent, you swing for free. |
| **Left-click** the ground | Walk toward the clicked cell. If a monster is one cell above, below, left or right of it, aim assist targets that monster and you fire instead. The knight tries the other axis if blocked and stops if neither works. |
| **Shift + left-click** in the playfield | Hold Shift before clicking to stop walking and fire in place, even on empty ground. Keep the button down for repeated shots. |
| **Right-click** | Strike an adjacent monster without spending mana. Hold to repeat. Click the ground to cancel movement, or right-click with a held item to return it. |
| Move the mouse | Hover over a creature, item, stat, stair, power icon or bulb for details. |
| **1** through **6** or click a power | Select a power without casting, including during a cooldown. |
| **Q** / **E** | Drink a health / mana potion. Each normally restores half the maximum, capped at full. A descending tone signals an empty stack or a full bulb. |
| **R** | Mend a quarter of your maximum health. Shares Nova's cooldown. |
| **F** | Guard against damage for one second. Shares Cross's cooldown. |
| **T** | Use a town scroll during play. Walk into the cyan portal to shop. |
| **C** | Toggle the character sheet. In town, return to the counter with C. Click LEVEL UP to assign pending points. |
| **I** | Toggle the 16-slot inventory and gold total on the right. |
| **Space** | Close the character sheet and inventory together. In town, return to the counter with the bag open. |
| **Esc** | Open the main menu. Click an entry to save, load, change volume, toggle music or smooth scrolling, restart, resume or exit. |
| **M** or click the minimap | Pause and open the discovered map. Repeat to return. |
| **+** in town | Leave the shop, like clicking DESCEND. |
| **Return** after defeat | Return to town at full health and mana. On Normal you lose 10% of carried gold, rounded down. |

On your next descent you return to the current entrance. All surviving
monsters, including those out of view, recover full HP. Ordinary kills
stay dead. The final fight resets completely. You keep your equipment,
inventory, experience and permanent stats.

For testing, add `--dev` to the play command. **+** and **-** then
travel down or up from anywhere and **Return** revives you in place.

### Saving and loading

Press **Esc** in town or the dungeon and click a line in the menu.
**RESUME** or **Esc** takes you back to play. During a disk transfer
the display and audio pause briefly.

![The main menu lists Save Game, Load Game, volume, music, scrolling, restart, resume and exit.](images/main-menu.png)

- **SAVE GAME** asks before overwriting the single file `CINDER05` on drive 8.
  Select **YES OVERWRITE** and wait for **SAVED CINDER05**. If you see
  **DRIVE 8 ERROR**, check that the drive is connected and writable.
- **LOAD GAME** warns that unsaved progress will be lost. Choose
  **YES LOAD GAME** to replace the current campaign. **NO / CANCEL** or
  **Esc** returns to the menu without changing anything.
- At the title, press **F5** to load directly. In the v0.05 release,
  use **SAVE DRIVE 8** to save and **F5** at the title to load.

![Confirmation asks Are you sure and warns that unsaved progress will be lost.](images/load-confirm.png)

A successful load opens the shop with your saved character, difficulty,
stock and campaign. Click **DESCEND** to enter the saved floor at its
entrance. A missing or damaged file shows **LOAD FAILED** in the menu.
You can resume the current game. A failed F5 load leaves the title visible.

This saves campaign progress. A load clears active portals, shots and
fires. Surviving enemies reset, and the final encounter starts over.
**RESTART** in the main menu begins a new character on the current difficulty.
It leaves your disk save alone.

The project launcher assigns drive 8 to `.local/saves`. Add
`--save-dir "C:\Games\CinderSaves"` to choose a different folder.
If you run the PRG directly, configure a writable drive 8 in VICE for
saves. A game without saves needs only the PRG. Keep a backup of
`CINDER05` before overwriting a character you want to revisit.

See the [save file format](save-format.md) for the version check, floor
records and an example character.

### Town scrolls

Start with two scrolls and carry up to four. The parchment left of the
mana bulb shows how many remain. **T** opens an animated **2x2** gate on clear floor
beside the knight. You keep your scroll if there is no room or a portal is
already open. Step into it and click **DESCEND** or press **+** in town.
You return to the same spot with the same monsters, loot, map and shots.
The portal closes. Changing dungeon floors also removes an unused portal.

### Experience

The blue segments under the skill buttons track XP. When you have points
to spend, a boxed **+** flashes at the right end of the bar. Click the
**+** to open the editor, or press **C** and click **LEVEL UP** at the
bottom of the character sheet. The **+** also works with either sheet open
or at the shop counter. In town, **Space** returns you to the counter.

![The gold LEVEL UP button beside LV 02 on the left sheet and a boxed plus at the right end of the XP bar.](images/level-ready.png)

Use the on-screen **+** and **-** beside STR, INT, DEX and CON.
Spend five points and click **OK**.
Cancel, Esc or closing with **C** or **Space** discards this draft and saves the
points for later. See [leveling up](equipment.md#leveling-up).

Defeat [Daemon on floor 16](depths.md#floor-16) to win. On the
victory screen, click **NEW GAME** or press **Return** to start over.

### Equipment

Open **C** and **I** together, or press **C** in town. Right-click a bag
item to equip it immediately. The old item goes into that same bag slot.
A ring uses an empty slot first, then replaces ring 1 when both are full.

To choose the destination yourself, click a filled slot to
carry its icon, then click a destination. Slots accept only compatible gear.
Open just one sheet to drop an item on the exposed half of the floor.
All gear needs a clear 2 by 2 patch. You can safely cancel a
selection with right-click. Both sheets pause combat.

Dots mark empty equipment and bag slots. Hover over an equipment slot for
its name. STR, INT, DEX, CON and derived stats sit below the figure. Potion
counts remain beside the bulbs. Hover over loot to read its name, stats,
powers and resale value. Hover above the skills to inspect active effects.
See [equipment and treasure](equipment.md) for rarities, bonuses and drops.

### Powers

**R** costs 24 mana and restores a quarter of maximum HP, rounded down.
An epic or better amulet reduces the cost to 18. **F** costs 18 mana.
An epic or better shield extends Guard to 1.5 seconds. Use either spell
after your first step. Each needs a fresh keypress. Mend shares Nova's
128-frame timer and Guard shares Cross's three-second timer. Casting
either member of a pair locks both until the bar clears.

| Key | Power | Pattern | Mana | Damage per hit | Cooldown in ticks |
| ---: | --- | --- | ---: | ---: | ---: |
| 1 | Bolt | One aimed shot | 5 | 4 | 12 NTSC / 10 PAL |
| 2 | Twin | Two aimed shots, six ticks apart | 8 | 6 | 16 |
| 3 | Fan | Aimed center with two flanking shots | 10 | 10 | 24 |
| 4 | Cross | Four cardinal shots and half a second of protection | 16 | 7 | 180 NTSC / 150 PAL |
| 5 | Frost | Four diagonals. Slows turns and suppresses ground fire for one second. Struck monsters skip a turn. | 18 | 8 | 64 |
| 6 | Nova | Eight directions. Struck monsters skip two turns. | 24 | 10 | 128 |

Damage in the table is before gear bonuses. Bolt and Twin are physical,
Fan is fire, and Cross, Frost and Nova are arcane. Daemon's attack
clock is independent of regular monster turns. His scales let through
a quarter of physical shot damage and half of spell damage. Right-click
melee bypasses the scales. Break the two seals before attacking him.

[Elites](depths.md#elite-monsters) have colored bodies and show their
trait when targeted. Move off a Burning trail and back away when
**BLAST! MOVE AWAY** appears. A ready [shield](equipment.md#powers)
blocks one physical hit automatically.

If you point at open ground within one character of a monster, the
label and aim move to that monster. Direct hits take priority. Ties go
up, down, left, then right. Diagonals stay unassisted. The crosshair stays where you pointed.

The top right names the active power. A gray number and shrinking bar
show a cooldown. Each active second has about 60 NTSC or 50 PAL ticks.
Shots already in flight continue independently. A cast needs enough mana
and room for the entire volley.

Start with **20 health**, **100 mana** and **two potions of each kind**.
Base mana recovery is one point every half second. Walk over gold or potions to
collect them. Each belt stack holds four. Spare bottles stay on the floor.
Gold briefly overrides the hover line. Walk over equipment to collect it. A full bag leaves the item on the ground.

The yellow diamond on the minimap marks the knight. The cyan outline
shows the current view. Allow about 1.4 seconds on NTSC or 1.6 on PAL
for the map to open. The larger map fits the whole level and reveals
the entrance and dark-blue exit as you explore. See [dungeon floors](depths.md) for the travel rules and enemy tactics. Close VICE to quit.

See [combat and timing](cavern-combat.md) for the interactive checks or
[the automated dungeon tour](full-dungeon.md) for the scripted benchmark.

## Other scripted tests

The [sized-creature test](sized-creatures-and-scrolling.md) is also scripted: its 2x2 player steps every eight video frames, while the camera can scroll one pixel each frame.

For the implemented composite artwork and colors, launch with `--tier sized --composite-art --visible`; the version without this flag remains the repeated-placeholder benchmark.

The [camera-anchor tour](camera-anchors.md) runs with `python tools/stress.py --tier anchors --visible`. The scripted knight walks through four directional triggers. Simulation pauses while the camera moves. This benchmark takes no controller input.
