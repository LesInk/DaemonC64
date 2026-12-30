# DaemonC64

| Title screen | Dungeon gameplay |
| :---: | :---: |
| [![A horned daemon breathes fire above the DaemonC64 v0.08 title menu and crosshair.](docs/images/title-v0.08.png)](docs/release-0.08.md) | [![The knight fires Nova near a green dragon and the entrance stairs on floor 1.](docs/images/cave-gameplay.png)](docs/cavern-combat.md#level-and-encounters) |

DaemonC64 is a free, unofficial fan-made project based on *Diablo*.
Diablo is a registered trademark of Blizzard Entertainment, Inc. Blizzard
reserves all rights to the original game and its characters. DaemonC64
is independently developed and has no affiliation with or endorsement
from Blizzard Entertainment.

**[Download DaemonC64 v0.08 for Windows, NTSC or PAL](https://github.com/LesInk/DaemonC64/releases/tag/v0.08)** · [Release notes](docs/release-0.08.md)

On 64-bit Windows, use the [per-user installer](installer/README.md). It downloads VICE 3.8 during setup and runs offline afterward. The installer is self-signed, so Windows may show an unknown publisher warning.

**New in v0.08** — Start **DaemonC64** for fullscreen play. The launcher waits for keyboard focus before capturing the mouse, so the pointer stays free if the game opens in the background. It also fixes crosshair drift at high display scaling. In **DaemonC64 (Windowed)**, press **Alt+M** to capture the mouse. See [startup help](installer/README.md#check-the-controls).

On a C64 or in your own emulator, choose the PRG for your video standard and use a 1351 mouse on port 1. See [controls](docs/controls.md) or [build the game from source](#play-in-vice).

Press **Esc** in town or the dungeon for
**SAVE GAME** and **LOAD GAME**. Loading asks before replacing your current
run. At the title, use **F5** to load and **Esc** for the main menu.
In town, **SELL ALL** asks before selling your bag contents. With both sheets
open, right-click a bag item to equip it. Click the flashing boxed **+** beside
the XP bar to spend points. See the [controls guide](docs/controls.md) for details.
The [music](docs/cavern-combat.md#music) now includes a fast loop for
Daemon's arena and a slower victory theme when he falls.

A single-player dungeon crawler for the Commodore 64, written in 6510 assembly.
Press **Return** or click at the title. Start with 20 gold in the town shop, choose your equipment, and click **DESCEND**.
The campaign has 15 generated floors and a final arena.
Take the dark-blue stairs down, then defeat Daemon on floor 16 to win.
Light-blue stairs go back up. Each arrival pauses combat until your first step.

Collect [equipment and treasure](docs/equipment.md) in seven rarities.
Deeper floors bring tougher enemies and better odds of rare loot.
The whole item on the ground matches its rarity color. Hover
to see the item level, bonuses, powers and resale value. In town, press **C**
to equip gear, **Shift-click** to sell, and **C** again to trade. You can
also inspect and select skills before entering the dungeon.

[![DaemonC64 character sheet and inventory. Nyx's Sword is equipped, with its bonuses and Leech power shown above the two panels.](docs/images/item-inspection.png)](docs/equipment.md)

From floor 4, watch for [elite monsters](docs/depths.md#elite-monsters).
Hover to identify their abilities. Back away from a fallen Explosive
elite before it bursts. A shield icon above the skills means your next
physical hit will be blocked.

## Play in VICE

The playable build uses Python 3, ACME 0.97 and GTK3 VICE 3.8.
Run this from the repository root, replacing the paths with your executables.

```powershell
python tools/stress.py --tier dungeon --play --acme "C:\path\to\acme.exe" --vice "C:\path\to\x64sc.exe"
```

The launcher defaults to NTSC and configures a 1351 mouse on port 1.
Add `--model pal` for PAL. In VICE, **Alt+M** releases or recaptures the mouse.

| Input | Action |
| --- | --- |
| F3 on the title | Cycle difficulty. Normal is the default |
| F5 on the title | Restore CINDER05 from drive 8. Start in town and descend to the saved floor |
| WASD or left-click the floor | Move. A click one cell above, below, left or right of a monster targets it with aim assist. |
| 1–6 | Select a power |
| Left-click a monster | Attack with the selected power, or use melee when adjacent and short on mana |
| Right-click an adjacent monster | Strike without spending mana |
| Shift + left-click in the dungeon | Fire from your position, even at empty ground |
| R / F | Mend wounds or cast Guard. These share cooldowns with Nova and Cross |
| Q / E | Drink a health or mana potion |
| T | Spend a scroll to open a portal. Step in to shop and click DESCEND to return |
| C / I | Toggle character or inventory. Open both to equip items |
| Space | Close both sheets or return to the counter in town |
| Shift-click in town | Sell a bag item or equipped gear immediately |
| C then LEVEL UP | Allocate five points with the mouse and confirm with OK |
| M / Esc | Open the map or main menu. Confirm SAVE GAME to save or LOAD GAME to return to your last save |
| Return after defeat | Recover in town for 10% of your gold on Normal. Survivors heal on descent. The final encounter resets. |

## Development

See the [balance review and trials](docs/balance.md). Use `--dev` with `--play` for +/- travel shortcuts and in-place resurrection.

The shop freezes the current floor. The stairs preserve kills, exploration,
collected room supplies and up to 28 recent equipment drops across floors 1-15.
Survivors return to their starting positions with full health.
See [travel](docs/depths.md) and [saving](docs/controls.md#saving-and-loading)
for the limits. The Python launcher uses `.local/saves` for drive 8. The Windows installer uses `%LOCALAPPDATA%\DaemonC64\Saves`.

The playable assembly entry point is
[`src/DaemonC64.asm`](src/DaemonC64.asm). To check gameplay and frame timing in
VICE on both video standards, use the same executable paths with
`python tools/stress.py --tier dungeon --check-play --model both`.
The [verification commands](PROJECT_PLAN.md#verification) also cover
equipment, progression, elite abilities and final boss fights.

[Controls](docs/controls.md) · [Game mechanics and timing results](docs/cavern-combat.md) · [Memory budget](docs/capacity.md) · [All documentation](docs/README.md)

## Offline documentation

Open the [rendering tutorial](docs/rendering-tutorial.html) in a browser to
edit an 8×8 character, follow the raster and try smooth scrolling.

Open [html/index.html](html/index.html) in a browser after downloading or
cloning the repository. The pages use the images and source files in this
checkout. No server is needed.

Edit the Markdown files and run `python tools/build_docs.py` to refresh
the HTML. See the [documentation workflow](docs/README.md#updating-the-html)
to automate this at commit time.
