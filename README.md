# DiabloC64

[![DiabloC64 v0.03 gameplay in the first cave with the knight, a green dragon, treasure and the full HUD](docs/images/cave-gameplay.png)](https://github.com/LesInk/DiabloC64/releases/tag/v0.03)

[![DiabloC64 v0.03 showing Maji's Crossbow, equipped gear and inventory](docs/images/item-inspection.png)](https://github.com/LesInk/DiabloC64/releases/tag/v0.03)

[Download DiabloC64 v0.03 for NTSC or PAL](https://github.com/LesInk/DiabloC64/releases/tag/v0.03)

A single-player dungeon crawler for the Commodore 64, written in 6510 assembly.
Start with 20 gold in the town shop, choose your equipment, and click **DESCEND**.
The C64 builds a new dungeon in about five seconds. Explore it, fight goblins,
skeletons and dragons, and return to the light-blue stairs to sell your loot.

## Play in VICE

The playable build on `main` uses Python 3, ACME 0.97 and GTK3 VICE 3.8.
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
| Q / E | Drink a health or mana potion |
| C / I | Toggle equipment or inventory. Open both to equip items |
| M / Esc | Open the map or settings |

## Development

The game currently supports one generated dungeon and a shop that preserves
your progress while you trade. The playable assembly entry point is
[`src/stress.asm`](src/stress.asm). To check gameplay and frame timing in
VICE on both video standards, use the same executable paths with
`python tools/stress.py --tier dungeon --check-play --model both`.

[Controls](docs/controls.md) · [Game mechanics and timing results](docs/cavern-combat.md) · [Memory and disk budget](docs/capacity.md) · [All documentation](docs/README.md)

## Offline documentation

Open [html/index.html](html/index.html) in a browser after downloading or
cloning the repository. The pages use the images and source files in this
checkout. No server is needed.

Edit the Markdown files and run `python tools/build_docs.py` to refresh
the HTML. See the [documentation workflow](docs/README.md#updating-the-html)
to automate this at commit time.
