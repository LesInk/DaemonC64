# DiabloC64

[![DiabloC64 on floor 1. The knight fires Nova near a green dragon and the entrance stairs. The blue XP bar sits below the skills.](docs/images/cave-gameplay.png)](docs/cavern-combat.md#level-and-encounters)

[![DiabloC64 character sheet and inventory. Nyx's Sword is equipped, with its bonuses and Leech power shown above the two panels.](docs/images/item-inspection.png)](docs/equipment.md)

[Play the current build in VICE](#play-in-vice) · [Download v0.04 for NTSC or PAL](https://github.com/LesInk/DiabloC64/releases/tag/v0.04)

A single-player dungeon crawler for the Commodore 64, written in 6510 assembly.
Start with 20 gold in the town shop, choose your equipment, and click **DESCEND**.
The campaign has 15 generated floors and a final arena.
Take the dark-blue stairs down, then defeat Cindermaw on floor 16 to win.
Light-blue stairs go back up. Each arrival pauses combat until your first step.

Collect [equipment and treasure](docs/equipment.md) in seven rarities.
Deeper floors bring tougher enemies and better odds of rare loot.
The whole item on the ground matches its rarity color. Hover
to see the item level, bonuses, powers and resale value. In town, press **C**
to equip gear, **Shift-click** to sell, and **C** again to trade. You can
also inspect and select skills before entering the dungeon.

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
| WASD or left-click the floor | Move |
| 1–6 | Select a power |
| Left-click a monster | Attack with the selected power, or use melee when adjacent and short on mana |
| Right-click an adjacent monster | Strike without spending mana |
| Shift + left-click in the dungeon | Fire from your position, even at empty ground |
| Q / E | Drink a health or mana potion |
| T | Spend a scroll to open a portal. Step in to shop and click DESCEND to return |
| C / I | Toggle character or inventory. Open both to equip items |
| Space | Close both sheets or return to the counter in town |
| Shift-click in town | Sell a bag item or equipped gear immediately |
| C then LEVEL UP | Allocate five points with the mouse and confirm with OK |
| M / Esc | Open the map or settings |
| Return after defeat | Recover in town for 10% of your gold. Survivors heal on descent. The final encounter resets. |

## Development

See the [balance review and trials](docs/balance.md). Use `--dev` with `--play` for +/- travel shortcuts and in-place resurrection.

The shop preserves the current floor during trade. Travel between dungeon floors
regenerates the destination from its seed. Your character carries over,
but monsters, ground loot and exploration reset. See the
[room and monster guide](docs/depths.md) for tactics and the full tour.

The playable assembly entry point is
[`src/DiabloC64.asm`](src/DiabloC64.asm). To check gameplay and frame timing in
VICE on both video standards, use the same executable paths with
`python tools/stress.py --tier dungeon --check-play --model both`.
The [verification commands](PROJECT_PLAN.md#verification) also cover
equipment, progression, elite abilities and final boss fights.

[Controls](docs/controls.md) · [Game mechanics and timing results](docs/cavern-combat.md) · [Memory and disk budget](docs/capacity.md) · [All documentation](docs/README.md)

## Offline documentation

Open [html/index.html](html/index.html) in a browser after downloading or
cloning the repository. The pages use the images and source files in this
checkout. No server is needed.

Edit the Markdown files and run `python tools/build_docs.py` to refresh
the HTML. See the [documentation workflow](docs/README.md#updating-the-html)
to automate this at commit time.
