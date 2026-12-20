# Controls

## Play the mixed-room dungeon

Run `python tools/stress.py --tier dungeon --play` to open the walking test
in VICE 3.8. The launcher selects a proportional Commodore 1351 mouse
on port 1 for this session. **Alt+M** releases or recaptures the mouse
with the standard GTK3 VICE hotkeys. Click the window for keyboard focus.
The white knight starts in Room 001. Try **D** for the east door or **S**
for the south door.

Move with **WASD** and aim the crosshair at a point on the playfield.
Use the top number row to cast, or left-click a numbered slot. Clicking
uses the last point the cursor crossed in the playfield. Press or click
once per cast. A new cast replaces the previous volley.

| Key or slot | Effect | Mana |
| --- | --- | ---: |
| 1 | Bolt travels toward the crosshair. | 5 |
| 2 | Twin fires toward the crosshair and in the opposite direction. | 8 |
| 3 | Fan spreads three shots around the aimed center shot. | 12 |
| 4 | Cross fires up, down, left and right. | 16 |
| 5 | Diagonal fires toward all four corners. | 16 |
| 6 | Nova fires in all eight directions. | 24 |

The crosshair travels over the header, dungeon and HUD. Point at a
creature, item, wall, minimap or power for a half-second description on
the top line. The power label includes its mana cost. Hover over the
red or blue orb to see current and maximum health or mana. Move away
and back to show the value again.

Both orbs start at 100. Mana regenerates by one point every half second.
Insufficient mana prevents a cast. Use **H** to subtract 10 health and
**J** to restore 10 for testing. Shots have no hit detection or damage yet.

Walls and monsters stop the knight. Loot stays on the floor. Monsters
can cross room centers and block doorways. Pans pause movement and clear
the current volley. The minimap tracks the knight. Close VICE to end the test.

The [automated dungeon tour](full-dungeon.md) runs separately with
`python tools/stress.py --tier dungeon --visible`. It follows a scripted
route through all 57 rooms.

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
