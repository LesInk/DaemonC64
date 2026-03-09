# Diablo64 Project Plan

_Last updated: 2026-03-09_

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
- [ ] Update `project-config.json` to use `cc65` toolkit and source `src/main.c`.
- [ ] Adjust `.vscode/tasks.json` so the default build task runs `cl65` with required flags.
- [ ] Verify CC65 availability via `cl65 --version`; install or adjust `PATH` if missing.
- [ ] Trigger build (`Terminal → Run Build Task…`) and fix any compiler errors.
- [ ] Launch "CC65 Vice Launch" configuration and confirm emulator boots the new build.

## Blockers / Risks
- CC65 toolchain may not be installed or on `PATH`.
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

## Session Close Notes (2026-03-09)
- Current playable path remains ACME + `src/main.asm` as defined in `project-config.json`.
- Crash-risk mitigations landed in assembly path:
  - Pattern dispatch now bounds-checks indexes before jump-table use.
  - Keyboard scan now configures CIA data-direction registers and uses explicit row masks.
- Local commits now capture baseline + crash hardening; current working tree should be clean after final commit.
- Next recommended debug target if crash persists: verify VIC memory register toggling (`$D018`) logic and CIA2 bank write masking (`$DD00`).

## Parking Lot
- Assess whether sprite logic in `src/main.asm` should be ported to C or integrated via inline assembly.
- Evaluate need for automated tests or regression checks (e.g., emulator scripting).
