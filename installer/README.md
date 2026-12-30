# DaemonC64 for Windows

Download **DaemonC64-v0.08-SelfSigned-Setup.exe** from the [v0.08 release](https://github.com/LesInk/DaemonC64/releases/tag/v0.08).
This build uses the same self-signed **DaemonC64 Local Test** certificate as v0.07. Windows may show
an unknown publisher warning. Check the file against the release's
`SHA256SUMS.txt` before running it. No certificate installation is needed.

Run the installer on 64-bit Windows 10 or 11. Setup
installs for your Windows account and needs no administrator password.
It downloads the [official GTK3 VICE 3.8 Windows archive](https://sourceforge.net/projects/vice-emu/files/releases/binaries/windows/GTK3VICE-3.8-win64.zip/download)
(40 MB), checks its SHA-256 and installs a private copy. Allow about
100 MB for installed files. A repair or upgrade downloads VICE again.
Once installed, the game runs offline.

## Check the controls

Choose **DaemonC64** for fullscreen or **DaemonC64 (Windowed)** for a
regular window from the Start menu. Both shortcuts use the same saves.
The optional desktop shortcut opens fullscreen. Launching
`DaemonC64.exe --windowed` also selects the windowed mode.

The v0.08 fullscreen launcher captures the mouse
automatically once the game has keyboard focus. If Windows leaves
the game behind another window, select VICE with **Alt+Tab** or its
taskbar button. The pointer stays free until then. The windowed
shortcut leaves capture off until you press **Alt+M**.

If v0.07 has trapped the pointer, select VICE with **Alt+Tab** and
press **Alt+M** to release it. Close the game before upgrading. Run the
v0.08 installer under the same account to keep using your save.

1. Look for the white crosshair on the title artwork.
2. Press **F3**. The difficulty should change. If it stays the same, use
   **Alt+Tab** to select VICE or click its taskbar button. In windowed
   mode you can click the title bar without starting the game.
3. Once VICE is active, move the mouse inside the game. If the crosshair
   stays still, press **Alt+M** once to capture the mouse. Press **Alt+M**
   again before switching away to release it. **Alt+D** toggles fullscreen.
4. Press **Return** to start or **F5** to load. **F3** cycles back to
   Normal after three presses. See [Controls](../docs/controls.md).

If input still fails, report which shortcut you used, the result of
the F3 test and the contents of `%LOCALAPPDATA%\DaemonC64\startup.log`.
The log records the launch mode and the first focus request. The
launcher adds the mouse result after the handoff. For example,
`activation declined` followed by `captured` means the game gained
focus later. The next launch replaces the file.

## Saving and loading

**Esc** opens the main menu. In
town or the dungeon, choose **SAVE GAME** or **LOAD GAME** and confirm.
A failed load leaves the current campaign intact. The title menu omits
both entries and **F5** loads directly. The launcher enables VICE 3.8's
`-debugcart` option so **EXIT VICE** can close the emulator after you
confirm.

In v0.05, press **Esc** in the dungeon, choose **SAVE DRIVE 8** and
confirm before quitting. The one [campaign save](../docs/save-format.md) lives
in `%LOCALAPPDATA%\DaemonC64\Saves`. Back it up before overwriting it.

Close the game and use **Settings > Apps > Installed apps > DaemonC64 >
Uninstall** to remove the game, private emulator and shortcuts. Windows
10 calls this page **Apps & features**. Saves survive uninstall. Other
VICE installations and their settings are independent.

## Build the installer

Use Python 3 with Pillow, ACME 0.97, Visual Studio 2022 C++ x64 Build
Tools with the Windows SDK and [Inno Setup 7](https://jrsoftware.org/isdl.php).
The Windows player needs none of these tools. Run this from the repository root.

```powershell
python installer/build.py
```

Use `--acme` and `--iscc` for custom executable paths. The script also
recognizes a portable compiler at `build\installer\tools\Inno Setup 7\ISCC.exe`.
It assembles the current NTSC game without development shortcuts, turns
the game's Daemon glyphs into the Windows icon, compiles the launcher
with the static C++ runtime and runs ISCC. Find the installer in
`build\installer\`. Only distribute the setup EXE. It contains the game,
launcher and private configuration. The VICE archive stays on SourceForge.

The launcher runs the separate `x64sc.exe` from the game directory with
a 1351 mouse on port 1 and the saves directory on virtual drive 8.
For startup problems check `%LOCALAPPDATA%\DaemonC64\vice.log`.
For a setup log, pass `/LOG="C:\path\to\setup.log"` to Setup.

## Verify Windows startup

The launcher starts VICE with `+mouse` and checks the new emulator
window for keyboard focus. In fullscreen it sends that window a single
F13 shortcut once focus is stable. The private `daemon.vhk` file maps F13
to mouse capture and preserves Alt+M. The launcher sets `GDK_SCALE=1`
for its process and its child to keep GTK pointer coordinates aligned
with screen pixels. Windows display settings and other VICE installs
are unaffected.

- Open the fullscreen shortcut from an active Explorer window. Check
  that F3 changes difficulty, the crosshair moves in both directions,
  and a click enters the shop without buying an item.
- Start from a background process. If Windows declines focus, verify
  that the desktop pointer stays free. Select VICE and repeat the test
  without pressing Alt+M first.
- Release the pointer with Alt+M. Wait a few seconds and check that it
  stays free. Press Alt+M again to recapture it.
- Run the windowed shortcut. Check that Alt+M turns capture on and off.

## Windows code signing

The default build produces an unsigned `DaemonC64-v0.08-Setup.exe`. For a release, use a valid code-signing
certificate with an accessible private key in the current user's Personal
store. The Windows SDK must include SignTool. The thumbprint identifies the
certificate and contains no private key.

```powershell
Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert | Format-Table Subject, NotAfter, Thumbprint
python installer/build.py --sign "YOUR_CERTIFICATE_THUMBPRINT"
```

Pass the 40 hexadecimal digits without spaces. The build signs the native
launcher, Inno uninstaller and setup EXE with SHA-256. SignTool requests
RFC 3161 timestamps from DigiCert and verifies the launcher and installer
against Windows trust policy before placing the package in
`build\installer\signed\`. The separately downloaded VICE files stay
unchanged. Keep all private keys and passwords outside the repository.

For an isolated build with a development certificate, use
`--test-cert` with its thumbprint. This skips timestamping and public trust
verification and produces a **Test-Setup.exe** in
`build\installer\test-signed\`. It uses the same install location and
AppId as the game. Test on a clean account. The v0.08 release
uses this build with a SelfSigned filename to distinguish it from the
unsigned installer. Renaming the file preserves the signature.

Self-signed certificates do not establish a verified publisher on other
PCs. Even a publicly signed release can trigger a warning until it earns
[SmartScreen reputation](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/smartscreen-reputation).

## Release checks

- Keep the AppId stable. Set [VERSION](../VERSION) to a number such as
  `1.00` without the leading `v`. The title screen and installer use this same file.
- Keep VICE at 3.8. The URL, hash, extracted byte count, launcher path
  and `ConfigVersion` in `vice.ini` must match. A missing version header
  causes a VICE warning on startup.
- Install as a standard user. Verify the shortcut targets, fullscreen
  title, mouse, audio, save and F5 restore. Check that a personal VICE
  configuration is unchanged.
- Run Setup again, check that the same save is available and that there
  is one entry in Installed apps. Uninstall through that entry and check
  that the shortcuts and application directory disappear while saves remain.

This is an unofficial fan project. See the [project notice](../README.md).
VICE supplies its own README and COPYING in the downloaded folder.
