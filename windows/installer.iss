; MusiqiApp Windows installer (per-user, no admin rights needed).
; Built in CI: iscc /DMyAppVersion=1.0.N windows\installer.iss
#ifndef MyAppVersion
  #define MyAppVersion "1.0.0"
#endif

[Setup]
AppId={{6B1F2C3A-8E4D-4F5B-9A7C-2D3E4F5A6B7C}
AppName=MusiqiApp
AppVersion={#MyAppVersion}
AppPublisher=Personal
DefaultDirName={localappdata}\Programs\MusiqiApp
DefaultGroupName=MusiqiApp
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=MusiqiApp-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\musiqi_app.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=force

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\MusiqiApp"; Filename: "{app}\musiqi_app.exe"
Name: "{autodesktop}\MusiqiApp"; Filename: "{app}\musiqi_app.exe"

[Run]
Filename: "{app}\musiqi_app.exe"; Description: "MusiqiApp-i ac"; Flags: nowait postinstall
