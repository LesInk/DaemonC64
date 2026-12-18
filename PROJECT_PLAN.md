# Diablo64 Project Plan

_Last updated: 2026-04-04_

## Purpose
Use this document to capture project intent, current focus, and outstanding work. Review it at the start of each session and update the sections below with fresh status notes.

## Vision & Context
- Target platform: Commodore 64 (C64)
- Tooling goal: migrate build pipeline from ACME assembler flow to CC65 C toolchain
- Current artifacts: `src/main.c`, `src/main.asm`, auto-generated Ninja build under `build/`

## Active Goals
1. Switch project configuration to CC65 (`project-config.json`, VS Code tasks/launch).
2. Validate CC65 build produces runnable PRG and launches under VICE.
3. Clean up legacy ACME pipeline artifacts once the CC65 flow is stable.

## Immediate Next Actions
- [ ] Either finish true double buffering in `src/main.asm` or stop flipping `$D018` each frame until both screen pages are maintained.
- [ ] Decide whether the next working build target is still ACME assembly or an actual CC65 migration, then align `project-config.json` and `.vscode/launch.json` to that decision.
- [ ] Update `project-config.json` to use `cc65` toolkit and source `src/main.c`.
- [ ] Adjust `.vscode/tasks.json` so the default build task runs `cl65` with required flags.
- [ ] Verify CC65 availability via `cl65 --version`; install or adjust `PATH` if missing.
- [ ] Trigger build (`Terminal → Run Build Task…`) and fix any compiler errors.
- [ ] Launch "CC65 Vice Launch" configuration and confirm emulator boots the new build.

## Blockers / Risks
- Assembly path currently flips the visible VIC text page without maintaining both buffers, which is likely to cause blank/stale frames.
- CC65 toolchain may not be installed or on `PATH`.
- VS Code CC65 launch settings are out of sync with the checked-in build flow (`make` launch config, no `Makefile`, missing `compile_commands.json`).
- Existing ACME-generated assets (Ninja file, `.prg`) could interfere if not regenerated.

## Notes & Decisions
- Keep `${defaultBuildTask}` label unchanged so launch configs continue to work.
- Retain `src/main.asm` for reference, but remove from build after CC65 flow succeeds.
- Use `build/` directory for all generated binaries and reports.

## Recent Activity Log
| Date       | Update |
|------------|--------|
| 2025-11-03 | Initial plan created; outlined steps to migrate to CC65 toolchain. |
| 2026-03-09 | Initialized local git repository and committed baseline import. |
| 2026-03-09 | Hardened `src/main.asm` with jump-table bounds checks and safer CIA keyboard scan setup. |
| 2026-03-09 | Confirmed VICE launch command from WSL using PowerShell `Start-Process` with quoted PRG argument. |
| 2026-04-04 | Static review found incomplete VIC page flipping in `src/main.asm`, stale CC65/editor config, and a dormant bounds bug in `src/main.c`. |

## Session Close Notes (2026-03-09)
- Current playable path remains ACME + `src/main.asm` as defined in `project-config.json`.
- Crash-risk mitigations landed in assembly path:
  - Pattern dispatch now bounds-checks indexes before jump-table use.
  - Keyboard scan now configures CIA data-direction registers and uses explicit row masks.
- Local commits now capture baseline + crash hardening; current working tree should be clean after final commit.
- Next recommended debug target if crash persists: verify VIC memory register toggling (`$D018`) logic and CIA2 bank write masking (`$DD00`).

## Session Close Notes (2026-04-04)
- Session outcome was review-only; no code changes were made outside this planning document.
- Highest-priority runtime issue: `src/main.asm` flips `$D018` every loop, but rendering still writes only to `$0400`, so the second text page is not being maintained.
- Tooling state is inconsistent: the repo still builds through ACME, while the documented next path is CC65; VS Code also contains a CC65 launch entry that calls `make` even though no `Makefile` is present.
- Dormant C migration risk remains in `src/main.c`: the disabled screen-fill loop starts `yCoord` at 25, which would index past the 25-entry offset tables if re-enabled.
- Local shell check during review did not find `acme` or `cl65` on `PATH`, so build/run status was not re-verified in this session.
- Recommended starting point next session: pick one near-term executable target.
  (1) Stabilize the current ACME/assembly build and fix the page-flip bug.
  (2) Complete the CC65 switch and remove stale ACME-oriented editor/debug settings.

## Parking Lot
- Assess whether sprite logic in `src/main.asm` should be ported to C or integrated via inline assembly.
- Evaluate need for automated tests or regression checks (e.g., emulator scripting).
