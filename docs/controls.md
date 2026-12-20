# Controls

These controls describe the current ACME assembly prototype built from [`src/main.asm`](../src/main.asm).

The [character-creature experiment](character-creatures.md) currently uses scripted movement, drops, and pickups in its automated tests.

The future input scheme is still under discussion: WASD movement with 1-6 skills and a Commodore 1351 mouse were proposed, alongside a no-keyboard requirement that needs clarification. The joystick behavior below documents the current implementation, not a final control decision. See [design open decisions](display-and-performance.md#open-decisions).

## Movement and actions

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

## Playing in VICE

Use **GTK3 VICE 3.8 (C64SC)**. The local installation already has the user's preferred controls configured. Preserve those settings when launching the game.

The keyboard keys or controller buttons used on the host computer depend on VICE's joystick mapping. Ensure the configured device is assigned to **port 2**. Exact host bindings have not yet been recorded here.

## Keyboard support

The prototype scans the C64 keyboard matrix but does not use the scan results for game actions. There are currently no dedicated in-game keyboard bindings for movement, pause, menus, or restart. Keyboard keys mapped to a joystick by VICE still work through joystick port 2.

## Verification status

The bindings above were checked against the assembly input loop and `FIRE_ACTION`. VICE 3.8 has been confirmed to load and start the program; individual movement and fire behavior still need playtesting.

The [sized-creature test](sized-creatures-and-scrolling.md) is also scripted: its 2?2 player steps every eight video frames, while the camera can scroll one pixel each frame.

For the implemented composite artwork and colors, launch with `--tier sized --composite-art --visible`; the version without this flag remains the repeated-placeholder benchmark.

The [camera-anchor tour](camera-anchors.md) runs with `python tools/stress.py --tier anchors --visible`. The scripted knight walks through four directional triggers. Simulation pauses while the camera moves. This benchmark takes no controller input.

The [full dungeon test](full-dungeon.md) runs with `python tools/stress.py --tier dungeon --visible`. The knight follows a closed route through 57 rooms. The header shows the current room number and its width by height. Its movement and camera crossings are automatic.
