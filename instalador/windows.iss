[Setup]
AppId={{7B1E4C52-5D0A-4F0E-9C3B-7A2F1D9E6B41}
AppName=Viledepths
AppVersion={#Version}
AppPublisher=Rubén Samper
DefaultDirName={localappdata}\Programs\Viledepths
DefaultGroupName=Viledepths
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\build
OutputBaseFilename=Viledepths-windows-setup
CloseApplications=yes
Compression=lzma2
SolidCompression=yes

[Files]
Source: "..\build\windows\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\Viledepths"; Filename: "{app}\Viledepths.exe"
Name: "{autodesktop}\Viledepths"; Filename: "{app}\Viledepths.exe"

[Run]
Filename: "{app}\Viledepths.exe"; Description: "Jugar ahora"; Flags: nowait postinstall
