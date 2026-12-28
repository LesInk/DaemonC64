# DaemonC64 v0.06

[Download v0.06 on GitHub](https://github.com/LesInk/DaemonC64/releases/tag/v0.06)

![The title screen shows V0.06 opposite ESC MENU.](images/title-v0.06.png)

## Choose a download

- **Windows 10 or 11, 64-bit** — Run `DaemonC64-v0.06-SelfSigned-Setup.exe`.
  The [installer](../installer/README.md) downloads VICE 3.8 (about 40 MB)
  and sets up the NTSC game for your account without administrator rights.
  After setup you can play offline. This build uses a new self-signed
  **DaemonC64 Local Test** certificate. Windows may warn about an unknown
  publisher. The release includes `SHA256SUMS.txt` for checking the downloads.
- **C64 or your own emulator** — Choose `DaemonC64-v0.06-NTSC.prg` or
  `DaemonC64-v0.06-PAL.prg` for your video standard. Connect a proportional
  1351 mouse to port 1. A writable drive 8 is optional for saves.

At the title, press **F3** to choose a difficulty, **Return** to start in
town or **F5** to load. **Esc** opens the settings menu. On a new floor,
combat waits for your first successful step.

## Continue a v0.05 game

Keep your **CINDER05** file and its name. The [save format](save-format.md)
is unchanged. The Windows launcher uses `%LOCALAPPDATA%\DaemonC64\Saves`.
There is one slot, so back it up before saving another character.

Press **Esc** in town or the dungeon to **SAVE GAME** or **LOAD GAME**.
Loading asks before replacing unsaved progress. After a successful load,
click **DESCEND** in town to return to the saved floor's entrance.
Surviving monsters return to full health. Active portals, fire and
projectiles disappear. The final encounter starts over.

## What's new since v0.05

- **Walk or fire.** A ground click that started during the keyboard scan
  could register as right Shift and fire a shot. The game now checks that
  input twice. Hold either Shift key before clicking to fire in place.
  Aim assist still targets a monster one cell above, below, left or right
  of an empty square.
- **Manage your gear.** Open **C** and **I** together, then right-click a
  bag item to equip it or swap it with the equipped item. In town,
  **SELL ALL** asks for confirmation and keeps equipped items, potions
  and scrolls. Click the flashing **+** beside the XP bar to spend points.
- **Fight Daemon.** The final boss has a new name and a faster battle
  theme. Break both seals and survive all three phases to hear the
  victory theme. The title and town share their own tune. The three
  dungeon tracks use different instruments.
- **Save and keep fighting.** This version fixes a crash that could occur
  when firing an aimed shot after saving.

![Daemon's second phase on floor 16 with fire around the player.](images/daemon-v0.06.png)

## Release checks

Each PRG is **60,329 bytes**, down from 63,373 in v0.05.
Two optimization passes left [2,897 bytes free](capacity.md) across
the measured regions. The complete game still fits in one PRG.

| Model | Checks | Measured frames | Lowest reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: |
| NTSC | 10 | 30,163 | 13.36% | 0 | 0 |
| PAL | 10 | 28,370 | 24.77% | 0 | 0 |

The checks used VICE 3.8 C64SC. They cover [combat](cavern-combat.md),
[equipment and mouse input](equipment.md#regression-checks), the
[16-floor tour](depths.md#repeat-the-tour) through victory, creating and
overwriting saves, restoring a campaign, rejecting missing, truncated or
damaged files, and loading a save written by the corresponding v0.05 PRG.
See `release-checks.json` for the individual runs.

These are scripted checks. [Earlier full campaign runs](campaign-runs.md)
recorded occasional missed frames. Physical C64 hardware and a full human
playthrough of v0.06 remain unverified.
