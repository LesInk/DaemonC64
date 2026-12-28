# DaemonC64 for Windows

Download **DaemonC64-v0.05-SelfSigned-Setup.exe** from the [v0.05 release](https://github.com/LesInk/DaemonC64/releases/tag/v0.05).
This build uses the **DaemonC64 Local Test** certificate. Windows may show
an unknown publisher warning. Check the file against the release's
`SHA256SUMS.txt` before running it. No certificate installation is needed.

Run the installer on 64-bit Windows 10 or 11. Setup
installs for your Windows account and needs no administrator password.
It downloads the [official GTK3 VICE 3.8 Windows archive](https://sourceforge.net/projects/vice-emu/files/releases/binaries/windows/GTK3VICE-3.8-win64.zip/download)
(40 MB), checks its SHA-256 and installs a private copy. Allow about
100 MB for installed files. A repair or upgrade downloads VICE again.
Once installed, the game runs offline.

Open **DaemonC64** from Start or the optional desktop shortcut. Press
**Return** to start or **F5** to load your last save. **Alt+M** releases
or recaptures the mouse. **Alt+D** switches between fullscreen and
windowed play. See [Controls](../docs/controls.md) for combat and equipment.

In a build from the current source, **Esc** opens the main menu. In
town or the dungeon, choose **SAVE GAME** or **LOAD GAME** and confirm.
A failed load leaves the current campaign intact. The title menu omits
both entries and **F5** loads directly. The launcher enables VICE 3.8's
`-debugcart` option so **EXIT VICE** can close the emulator after you
confirm. This feature is newer than the v0.05 installer.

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

## Windows code signing

The default build produces an unsigned `DaemonC64-v0.06-Setup.exe`. For a release, use a valid code-signing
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
AppId as the game. Test on a clean account. The private v0.05 release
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
