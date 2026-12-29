#define Name "Chavder CIC Desktop"
#define Exe "chavder-cic.exe"

[Setup]
AppId=Chavder.CIC.Desktop
AppName={#Name}
AppVersion={#AppVersion}
VersionInfoVersion={#AppVersion}.0
AppPublisher=Chavder
AppPublisherURL=https://github.com/chavder-1st/BMW-CIC-Emulator
AppSupportURL=https://github.com/chavder-1st/BMW-CIC-Emulator/issues
DefaultDirName={localappdata}\Programs\{#Name}
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
WizardStyle=modern
SetupIconFile=chavder-cic.ico
UninstallDisplayIcon={app}\{#Exe}
OutputBaseFilename=Chavder-CIC-Setup
Compression=lzma2
SolidCompression=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "german"; MessagesFile: "compiler:Languages\German.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "payload\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{userprograms}\{#Name}"; Filename: "{app}\{#Exe}"; WorkingDir: "{app}"
Name: "{userdesktop}\{#Name}"; Filename: "{app}\{#Exe}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#Exe}"; WorkingDir: "{app}"; Description: "{cm:LaunchProgram,{#Name}}"; Flags: nowait postinstall skipifsilent
