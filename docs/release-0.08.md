# DaemonC64 v0.08

[Download v0.08 on GitHub](https://github.com/LesInk/DaemonC64/releases/tag/v0.08)

![DaemonC64 title screen with the crosshair, Alt+M hint and version V0.08.](images/title-v0.08.png)

## Fullscreen startup on Windows

Open **DaemonC64** from Start or the desktop. The game opens fullscreen
and captures the mouse once VICE has keyboard focus. If another window
stays in front, your desktop pointer remains free. Select VICE with
**Alt+Tab** or its taskbar button. The crosshair should then follow
the mouse automatically.

The launcher also corrects a scaling problem that could send the
crosshair toward the lower-right corner. It applies the change only to
the game's private VICE session. Windows display settings stay the same.

For windowed play, choose **DaemonC64 (Windowed)** from Start and press
**Alt+M** to capture the mouse. In either mode, **Alt+M** releases or
recaptures it. **Alt+D** switches between windowed and fullscreen play.

## Install or upgrade

- **Windows 10 or 11, 64-bit** — Close the previous game and run
  `DaemonC64-v0.08-SelfSigned-Setup.exe` under the same Windows account.
  [Setup](../installer/README.md) installs the NTSC game without
  administrator rights and downloads VICE 3.8 (about 40 MB). Play works
  offline after installation. The installer uses the same self-signed
  certificate as v0.07. Windows may warn about an unknown publisher.
  Check the download against `SHA256SUMS.txt`.
- **C64 or your own emulator** — Choose `DaemonC64-v0.08-NTSC.prg` or
  `DaemonC64-v0.08-PAL.prg` for your video standard. Use a 1351 mouse
  on port 1. Each PRG differs from v0.07 only in the title version.
  The fullscreen and scaling fixes are in the Windows launcher.

Keep [CINDER05](save-format.md) in place to continue a v0.05, v0.06 or
v0.07 save. The Windows folder is `%LOCALAPPDATA%\DaemonC64\Saves`.
Press **F5** at the title to load. A writable drive 8 is needed for
saving in your own emulator.

## Check the controls

Press **F3** to cycle difficulty and move the mouse left and right to
check the crosshair. Press **Return** or click to begin in town.
If the game still ignores input, see [Windows startup help](../installer/README.md#check-the-controls).
The log at `%LOCALAPPDATA%\DaemonC64\startup.log` records the display
mode, initial focus result and mouse capture outcome. Copy it before
the next launch. See [Controls](controls.md) for the full list.

## Release checks

| Model | Checks | Measured frames | Lowest reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: |
| NTSC | 12 | 33,065 | 13.36% | 0 | 0 |
| PAL | 12 | 31,272 | 24.75% | 0 | 0 |

In VICE 3.8, both builds completed combat at normal speed, equipment
checks, the 16-floor tour through victory, drive 8 tests and loading
saves from all three prior releases with save support. Each PRG is
60,329 bytes. See `release-checks.json` for individual results.

On a 3840 × 2160 Windows display at 150% scaling, the launcher tests
covered fullscreen focus, background activation, manual capture in a
window, F3, mouse movement, entering the shop and minimizing VICE.
The pointer returned to its starting point in a separate test with
2× GTK scaling inherited by the launcher. The test used simulated
desktop input. A fresh install, native 200% Windows scaling, an
ultrawide monitor and physical C64 hardware remain unverified.
