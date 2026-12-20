# Controls

## Play cavern combat

Run `python tools/stress.py --tier dungeon --play` for NTSC or append
`--model pal`. The launcher uses VICE 3.8 with sound and a proportional
Commodore 1351 on port 1. Click the window for keyboard focus. **Alt+M**
releases or recaptures the host mouse with the standard GTK3 VICE shortcuts.

**Start in town** with 20 gold. Click a gear row to buy it for 5 gold,
or click HP / MP to buy a potion for 2. Click a bag item, then **SELL
HELD** for 3 gold. **DESCEND** enters floor 1. Allow about five seconds to
build each floor. The header shows the floor and room style. **FL** beside the minimap keeps the two-digit floor visible while you inspect an item.

Walk over dark-blue stairs to go down or light-blue stairs to go up.
Floor 1 leads up to the shop. Returning from the shop resumes the same
floor. Between dungeon floors you keep your character and inventory.
The layout repeats on a return visit, with fresh monsters, loot and discovery.

| Input | Action |
| --- | --- |
| **W A S D** | Step north, west, south or east. Cancels automatic movement. |
| **Left-click** a monster | Fire the selected power. Hold for repeated shots. If you lack the mana and the monster is adjacent, you swing for free. |
| **Left-click** elsewhere in the playfield | Walk toward a cell when aim assistance finds no creature. The knight tries the other axis if blocked and stops if neither works. |
| **Right-click** | Cancel walking or put a held item back. |
| Move the mouse | Hover over a creature, item, stair, power icon or bulb for details. |
| **1** through **6** or click a power | Select a power without casting, including during a cooldown. |
| **Q** / **E** | Drink a health / mana potion. Each normally restores half the maximum, capped at full. A descending tone signals an empty stack or a full bulb. |
| **C** | Toggle the character sheet and equipment on the left. |
| **I** | Toggle the 16-slot inventory and gold total on the right. |
| **Esc** | Open settings. Click minus or plus to adjust master volume, or toggle music and smooth scrolling. Restart asks for confirmation. |
| **M** or click the minimap | Pause and open the discovered map. Repeat to return. |
| **+** | Test descent from anywhere in play, or leave town. Stops at floor 64. |
| **-** | Test ascent from anywhere in play. From floor 1 this opens town. |
| **Return** after defeat | Stand back up in place at full health with a short grace period. |

### Equipment

Open **C** and **I** together to swap equipment. Click a filled slot to
carry its icon, then click a destination. Slots accept only compatible gear.
Open just one sheet to drop an item on the exposed half of the floor.
A sword or shield needs a clear 2 by 2 patch. You can safely cancel a
selection with right-click. Both sheets pause combat.

Empty silhouettes show the slot type on hover. Dotted spaces are free bag
slots. The character sheet lists STR, INT, DEX and CON with derived stats
and potion counts below the slots. Hover over loot to read its name, stats
and any power. Hover above the skills to inspect active effects.
See [equipment and treasure](equipment.md) for rarities, bonuses and drops.

### Powers

| Key | Power | Pattern | Mana | Damage per hit | Cooldown in ticks |
| ---: | --- | --- | ---: | ---: | ---: |
| 1 | Bolt | One aimed shot | 5 | 4 | 8 |
| 2 | Twin | Aimed shot plus its reverse | 8 | 5 | 16 |
| 3 | Fan | Aimed center with two flanking shots | 12 | 5 | 32 |
| 4 | Cross | Four cardinal directions | 16 | 7 | 32 |
| 5 | Diagonal | Four diagonals | 18 | 8 | 64 |
| 6 | Nova | All eight directions | 24 | 10 | 128 |

Damage in the table is before gear bonuses. Bolt and Twin are physical,
Fan and Diagonal are fire, and Cross and Nova are arcane.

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
shows the current view. The larger map fits the whole level and reveals
the entrance and dark-blue exit as you explore. See [dungeon floors](depths.md) for the travel rules and enemy tactics. Close VICE to quit.

See [combat and timing](cavern-combat.md) for the interactive checks or
[the automated dungeon tour](full-dungeon.md) for the scripted benchmark.

## Original joystick prototype

These controls apply to [src/main.asm](../src/main.asm).

The game reads **C64 joystick port 2**.

| Joystick input | Action |
| --- | --- |
| Up | Move the character up. |
| Down | Move the character down. |
| Left | Move the character left. |
| Right | Move the character right. |
| Fire | Shift the background text screen left and advance the background pattern. Hold to repeat. |

Direction inputs are checked independently, allowing diagonal movement. Movement continues while a direction is held.

Fire currently triggers a scrolling test action; no attack is implemented by this handler.

### Joystick setup in VICE

Use **GTK3 VICE 3.8 (C64SC)**. The local installation already has the user's preferred controls configured. Preserve those settings when launching the game.

The keyboard keys or controller buttons used on the host computer depend on VICE's joystick mapping. Ensure the configured device is assigned to **port 2**. Exact host bindings have not yet been recorded here.

### Keyboard support in the joystick prototype

The prototype scans the C64 keyboard matrix but does not use the scan results for game actions. There are currently no dedicated in-game keyboard bindings for movement, pause, menus, or restart. Keyboard keys mapped to a joystick by VICE still work through joystick port 2.

### Joystick verification

The bindings above were checked against the assembly input loop and `FIRE_ACTION`. VICE 3.8 has been confirmed to load and start the program; individual movement and fire behavior still need playtesting.

## Other scripted tests

The [sized-creature test](sized-creatures-and-scrolling.md) is also scripted: its 2?2 player steps every eight video frames, while the camera can scroll one pixel each frame.

For the implemented composite artwork and colors, launch with `--tier sized --composite-art --visible`; the version without this flag remains the repeated-placeholder benchmark.

The [camera-anchor tour](camera-anchors.md) runs with `python tools/stress.py --tier anchors --visible`. The scripted knight walks through four directional triggers. Simulation pauses while the camera moves. This benchmark takes no controller input.
