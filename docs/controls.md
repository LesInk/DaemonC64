# Controls

## Play the mixed-room dungeon

Run `python tools/stress.py --tier dungeon --play` to open the walking test
in VICE 3.8. Click the emulator window to give it keyboard focus. The white
2 by 2 knight starts in Room 001. Try **D** for the east door or **S** for
the south door.

| Key | Action |
| --- | --- |
| W / A / S / D | Move up / left / down / right. Hold to keep walking. |
| 1 | Bolt fires straight ahead. |
| 2 | Twin fires forward and backward. |
| 3 | Fan fires three shots in a forward spread. |
| 4 | Cross fires up, down, left and right. |
| 5 | Diagonal fires toward all four corners. |
| 6 | Nova fires in all eight directions. |

The knight faces the last direction you tried, even when blocked. Walls
and monsters stop you. Loot stays on the floor. Monsters can cross room
centers and stand in doorways. Wait for an opening or take another route.

Use the top number row. Press once per cast. The header names the power
and its slot lights up. Casting again replaces the current volley. Powers
are visual previews with no damage, hit detection or mana cost. A camera
pan clears the current shots and pauses movement. The minimap tracks the
knight. Close VICE to end the test.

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
