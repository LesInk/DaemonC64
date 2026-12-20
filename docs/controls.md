# Controls

## Play cavern combat

Run `python tools/stress.py --tier dungeon --play` for NTSC or append
`--model pal`. The launcher uses VICE 3.8 with sound and a proportional
Commodore 1351 on port 1. Click the window for keyboard focus. **Alt+M**
releases or recaptures the host mouse with the standard GTK3 VICE shortcuts.

The white knight starts beside the light-blue stairs. Take a moment to
look around. Monsters wait until your first movement command or cast.

| Input | Action |
| --- | --- |
| **W A S D** | Step north, west, south or east. Cancels mouse travel. |
| **Right-click** the floor | Walk toward a cell. The knight tries the other axis if blocked and stops if neither works. |
| Move the mouse | Aim anywhere in the playfield. Hover over a creature, item, stair, power or bulb to keep its information on the top line. |
| **1** through **6** | Select a power without casting, including during a cooldown. |
| **Left-click** the playfield | Fire the active power. Hold for repeated shots. |
| **Left-click** a power | Select that power. Start a new click in the playfield to fire. |
| **Q** / **E** | Drink a health / mana potion. Each restores half of the maximum, capped at full. |
| **M** or click the minimap | Pause and open the discovered map. Repeat to return. |
| **Return** after defeat | Stand back up in place at full health with a short grace period. |

| Key | Power | Pattern | Mana | Damage per hit | Cooldown in ticks |
| ---: | --- | --- | ---: | ---: | ---: |
| 1 | Bolt | One aimed shot | 5 | 4 | 8 |
| 2 | Twin | Aimed shot plus its reverse | 8 | 5 | 16 |
| 3 | Fan | Aimed center with two flanking shots | 12 | 5 | 32 |
| 4 | Cross | Four cardinal directions | 16 | 7 | 32 |
| 5 | Diagonal | Four diagonals | 18 | 8 | 64 |
| 6 | Nova | All eight directions | 24 | 10 | 128 |

If you point at open ground within one character of a monster, the
label and aim move to that monster. Direct hits take priority. Ties go
up, down, left, then right. Diagonals stay unassisted. Your crosshair
and right-click destination stay where you pointed.

The top right names the active power. A gray number and shrinking bar
show a cooldown. Each active second has about 60 NTSC or 50 PAL ticks.
Shots already in flight continue independently. A cast needs enough mana
and room for the entire volley.

Start with **20 health**, **100 mana** and **two potions of each kind**.
Mana recovers one point every half second. Walk over gold or potions to
collect them. Each belt stack holds four. Spare bottles stay on the floor.
Gold briefly overrides the hover line. Swords and shields remain scenery.

The yellow diamond on the minimap marks the knight. The cyan outline
shows the current view. The larger map fits the whole level and reveals
the entrance and dark-blue exit as you explore. Stairs are landmarks for
now. Close VICE to quit.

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
