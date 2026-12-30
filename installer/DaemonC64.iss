; Keep AppId stable across releases so upgrades reuse the same uninstall entry.
#define VersionFile FileOpen(AddBackslash(SourcePath) + "..\VERSION")
#define GameVersion FileRead(VersionFile)
#expr FileClose(VersionFile)
#ifndef Stage
  #define Stage "..\build\installer"
#endif
#define ViceArchive "GTK3VICE-3.8-win64.zip"
#define ViceURL "https://downloads.sourceforge.net/project/vice-emu/releases/binaries/windows/" + ViceArchive
#define ViceSHA256 "ee21e508a36580115857fd926404cbcbd50c4657e1064fdaadee864d3ff9208d"

[Setup]
AppId={{E91C36FE-299A-4EB0-BEC9-C66708F97AC1}
AppName=DaemonC64
AppVersion={#GameVersion}
AppPublisher=LesInk
AppPublisherURL=https://github.com/LesInk/DaemonC64
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DefaultDirName={localappdata}\Programs\DaemonC64
DisableDirPage=yes
DisableProgramGroupPage=yes
Uninstallable=yes
CreateUninstallRegKey=yes
UninstallDisplayName=DaemonC64
UninstallDisplayIcon={app}\DaemonC64.exe
AppMutex=Local\DaemonC64.Game
WizardStyle=modern dynamic
SetupIconFile={#Stage}\DaemonC64.ico
Compression=lzma2
SolidCompression=yes
ArchiveExtraction=full
OutputDir={#Stage}
#ifdef SignBuild
  SignTool=daemon
  SignedUninstaller=yes
#endif
#ifdef TestSignature
  OutputBaseFilename=DaemonC64-v{#GameVersion}-Test-Setup
#else
  OutputBaseFilename=DaemonC64-v{#GameVersion}-Setup
#endif

[Messages]
ReadyLabel1=Setup will install DaemonC64 for your Windows account. It will download and verify a private copy of VICE 3.8 (40 MB) from SourceForge. You can play offline after installation.
FinishedLabel=DaemonC64 is ready. Fullscreen play captures the mouse when the game has focus. Alt+M releases or captures it. Return starts a game and F5 resumes a save. For a window, open DaemonC64 (Windowed) from Start.
UninstalledAll=DaemonC64 has been removed. Your saved game, if any, has been kept in the DaemonC64\Saves folder under Local AppData.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
; The ZIP already has a GTK3VICE-3.8-win64 root. Inno verifies it before
; extraction and records each extracted file for rollback and uninstall.
; ExternalSize is the unpacked size, not the size of the download.
Source: "{#ViceURL}"; DestName: "{#ViceArchive}"; DestDir: "{app}"; \
  Hash: "{#ViceSHA256}"; ExternalSize: 99350142; \
  Flags: external download extractarchive ignoreversion recursesubdirs createallsubdirs
; Inno signs the freshly compiled launcher only when SignTool is enabled.
Source: "{#Stage}\DaemonC64.exe"; DestDir: "{app}"; Flags: ignoreversion sign
Source: "{#Stage}\ntsc\walk.prg"; DestDir: "{app}"; DestName: "DaemonC64.prg"; Flags: ignoreversion
Source: "vice.ini"; DestDir: "{app}"; Flags: ignoreversion
Source: "daemon.vhk"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\DaemonC64"; Filename: "{app}\DaemonC64.exe"; WorkingDir: "{app}"
Name: "{userprograms}\DaemonC64 (Windowed)"; Filename: "{app}\DaemonC64.exe"; Parameters: "--windowed"; WorkingDir: "{app}"
Name: "{userdesktop}\DaemonC64"; Filename: "{app}\DaemonC64.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\DaemonC64.exe"; WorkingDir: "{app}"; Description: "Play DaemonC64"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Saves belong to the player. Never recursively delete the data directory.
Type: files; Name: "{localappdata}\DaemonC64\vice.log"
Type: files; Name: "{localappdata}\DaemonC64\startup.log"
Type: dirifempty; Name: "{localappdata}\DaemonC64\Saves"
Type: dirifempty; Name: "{localappdata}\DaemonC64"
