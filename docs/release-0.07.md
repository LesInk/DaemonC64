# DaemonC64 v0.07

[Download v0.07 on GitHub](https://github.com/LesInk/DaemonC64/releases/tag/v0.07)

![A white crosshair over the flames and an Alt+M reminder on the title screen.](images/title-v0.07.png)

## Start in a window or fullscreen

On 64-bit Windows 10 or 11, run `DaemonC64-v0.07-SelfSigned-Setup.exe`.
The [installer](../installer/README.md) downloads and verifies VICE 3.8
(about 40 MB) and installs the NTSC game for your account without
administrator rights. Play works offline after setup. The installer uses
the same self-signed **DaemonC64 Local Test** certificate as v0.06.
Windows may warn about an unknown publisher. Check your download against
`SHA256SUMS.txt`.

The Start menu now has two shortcuts. **DaemonC64** opens fullscreen.
**DaemonC64 (Windowed)** opens in a regular window. Both use the same
save. The launcher requests focus once if VICE needs it. If Windows
declines, the launcher flashes the taskbar button.

For a C64 or your own emulator, choose `DaemonC64-v0.07-NTSC.prg` or
`DaemonC64-v0.07-PAL.prg` to match your video standard. Use a proportional
1351 mouse on port 1 and a writable drive 8 for saves.

## Check keyboard and mouse input

1. Open **DaemonC64 (Windowed)**. Look for **V0.07** and the outlined white crosshair.
2. Press **F3**. If the difficulty stays the same, click the window title bar or select VICE with **Alt+Tab**, then try again. Three presses cycle back to your starting difficulty.
3. Move the mouse inside the game. If the difficulty changes but the crosshair stays still, press **Alt+M** once to toggle mouse capture and try moving again.
4. Press **Return** or click to begin. Holding that click through the transition to town no longer buys an item. **Alt+D** toggles fullscreen.

If input still fails, note which shortcut you used and what happened
when you pressed **F3**. Copy both lines of
`%LOCALAPPDATA%\DaemonC64\startup.log` before launching again. They
record the display mode and the result of the startup focus check.

## Continue a v0.05 or v0.06 game

Keep your [CINDER05 save](save-format.md) in place and press **F5** at
the title. The Windows save folder is `%LOCALAPPDATA%\DaemonC64\Saves`.
In town or the dungeon, **Esc** opens the menu with **SAVE GAME** and
**LOAD GAME**. There is one slot. Back it up before saving a different
character. See [Controls](controls.md) for the full list.

## Release checks

| Model | Checks | Measured frames | Lowest reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: |
| NTSC | 11 | 31,614 | 13.36% | 0 | 0 |
| PAL | 11 | 29,821 | 25.02% | 0 | 0 |

Each PRG is 60,329 bytes. The VICE 3.8 tests checked the title pointer
and settings, combat at normal speed, equipment, all 16 floors through
victory, drive 8 saves and loading saves from v0.05 and v0.06. See
`release-checks.json` for the individual runs.

Both shortcuts started the staged Windows launcher with the 1351 enabled
on a 3840 × 2160 display. Windows declined focus for these automated
background launches. Sending F3 and Return directly to VICE changed the
difficulty and opened the shop. The focus tests simulated a granted
request. Physical input on an ultrawide display, a fresh installation,
real C64 hardware and a full human playthrough remain unverified.
