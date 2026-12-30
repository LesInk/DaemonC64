# Project documentation

- [v0.08 release](release-0.08.md) covers automatic mouse capture in fullscreen, high-DPI displays and the windowed fallback.
- [v0.07 release](release-0.07.md) adds windowed startup, a title crosshair and help with keyboard focus and mouse capture.
- [v0.06 release](release-0.06.md) covers downloads, controls, upgrading saves and verification.
- [v0.05 release](release-0.05.md) includes the earlier screenshots, changes, verification and playtest notes.
- [Windows installer](../installer/README.md) covers setup, saves, uninstalling and signing a build.
- [Complete campaign runs](campaign-runs.md) records full games in VICE with cycle counts, floor and character progression, deaths and timing traces.
- [Balance review and tuning](balance.md) compares five builds and three progression runs against the final boss.
- [Controls](controls.md) covers the game and VICE setup.
- [Save file format](save-format.md) maps every byte of `CINDER05` and includes an annotated example.
- [Equipment and treasure](equipment.md) covers leveling up, equipment, item powers and drop chances.
- [Dungeon floors](depths.md) covers travel, monster tactics and the final showdown.
- [Rendering tutorial](rendering-tutorial.html) shows how DaemonC64 draws characters, moves monsters and scrolls the dungeon. Open the downloaded HTML file in a browser to try the interactive examples. The tutorial covers commit `9d15c8c`, before the two optimization passes.
- [Content budget](capacity.md) tracks free RAM and the space shared by the title, game and save record.
- [Cavern combat](cavern-combat.md) explains the playable dungeon, combat rules, maps and timing tests.
- [Display and performance design](display-and-performance.md): screen layout, HUD, frame-rate priorities, scrolling milestones, and open decisions.
- [Repeatable stress test](stress-test.md): workloads, acceptance policy, and implementation progress.
- [Running stress tests](running-stress-tests.md): build/run commands, automated checks, artifacts, and current coverage limits.
- [Character-creature experiment](character-creatures.md): 8-pixel actor steps, persistent ground items, frame-cycled sprite effects, and branch comparison.

- Historical [sized creatures and smooth scrolling](sized-creatures-and-scrolling.md): mixed footprints, 2x2 player, larger treasure, and per-pixel camera movement.

- [Composite artwork and object colors](composite-art.md): corrected multi-tile knight/dragon/item artwork requirements and the preserved demo checkpoint.

- [Mixed room sizes in the full dungeon](full-dungeon.md) includes the room plan and stress test results for 255 monsters.

- [Project plan](../PROJECT_PLAN.md) records development milestones.
- [Benchmark baselines](../tests/baselines/README.md) describes the reference measurements.

## Updating the HTML

Edit the Markdown sources. The renderer mirrors them under `html/`, naming
each README page `index.html`. The shared stylesheet is `html/style.css`.
From the repository root, install the renderer once and rebuild the pages.

```powershell
python -m pip install markdown-it-py==4.0.0
python tools/build_docs.py
python tools/build_docs.py --check
```

Open [the local HTML index](../html/docs/index.html) to review the result.
The check exits with an error if the pages are stale. Include the generated
pages in the same commit as their sources.

For automatic updates, run `git config --local core.hooksPath .githooks`
once per clone. If you already use a different hook directory, call
`python tools/build_docs.py --staged` from your existing pre-commit hook
instead. The hook renders the staged Markdown and stages the corresponding
pages. Unstaged Markdown edits stay out of the commit.
