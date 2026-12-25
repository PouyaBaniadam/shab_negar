#ifndef MyAppVersion
  #define MyAppVersion "1.0.5"
#endif
#ifndef MyAppExe
  #define MyAppExe "local_diary.exe"
#endif

[Setup]
AppId={{A7E4C910-5B2F-4E38-9C1A-8D6E2F0B41A9}
AppName=ShabNegar
AppVersion={#MyAppVersion}
AppPublisher=ShabNegar
DefaultDirName={autopf}\ShabNegar
DefaultGroupName=ShabNegar
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\..
OutputBaseFilename=shabnegar-windows-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
DisableProgramGroupPage=yes
#if FileExists(AddBackslash(SourcePath) + "..\..\windows\runner\resources\app_icon.ico")
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\ShabNegar"; Filename: "{app}\{#MyAppExe}"
Name: "{autodesktop}\ShabNegar"; Filename: "{app}\{#MyAppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExe}"; Description: "{cm:LaunchProgram,ShabNegar}"; Flags: nowait postinstall skipifsilent