; Установщик для Windows 10/11. Нужен Inno Setup 6: https://jrsoftware.org/isinfo.php
; Сначала запустите build.bat, потом откройте этот файл в Inno Setup → Compile.
#define AppName "MusicBox Beats Radio"
#define AppVer  "1.0.0"

[Setup]
AppId={{8C3E1F2A-6B7D-4E59-9A11-3F5C2D8B7A01}
AppName={#AppName}
AppVersion={#AppVer}
AppPublisher=Alex Pioneer
AppPublisherURL=https://musicboxbeats.life/
DefaultDirName={autopf}\MusicBoxBeatsRadio
DefaultGroupName={#AppName}
OutputDir=installer
OutputBaseFilename=MusicBoxBeatsRadio-Setup-{#AppVer}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=app.ico
UninstallDisplayIcon={app}\MusicBoxBeatsRadio.exe
PrivilegesRequired=lowest
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[Files]
Source: "dist\MusicBoxBeatsRadio\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\MusicBoxBeatsRadio.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\MusicBoxBeatsRadio.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\MusicBoxBeatsRadio.exe"; Flags: nowait postinstall skipifsilent
