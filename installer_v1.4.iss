; Script Inno Setup para ECG Monitor v1.4
; Maurinsoft

#define MyAppName "ECG Monitor"
#define MyAppVersion "1.4"
#define MyAppPublisher "Maurinsoft"
#define MyAppURL "https://maurinsoft.com.br"
#define MyAppExeName "ECGMonitor.exe"

[Setup]
AppId={{D8F9A3B1-2C4E-4567-9A10-123456789ABC}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName={autopf}\Maurinsoft\ECGMonitor
DefaultGroupName=Maurinsoft\ECG Monitor
AllowNoIcons=yes
OutputDir=D:\projetos\maurinsoft\ECG\bin
OutputBaseFilename=ECGMonitor_v1.4_Setup
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
SetupIconFile=D:\projetos\maurinsoft\ECG\Lazarus\ECGMonitor.ico
UninstallDisplayIcon={app}\{#MyAppExeName}

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "D:\projetos\maurinsoft\ECG\Lazarus\ECGMonitor.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "D:\projetos\maurinsoft\ECG\Lazarus\updates\ecg_update.ps1"; DestDir: "{app}\updates"; Flags: ignoreversion
Source: "D:\projetos\maurinsoft\ECG\Lazarus\sqlite3.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "D:\projetos\maurinsoft\ECG\Lazarus\img\*"; DestDir: "{app}\img"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "D:\projetos\maurinsoft\ECG\models\*"; DestDir: "{app}\models"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "D:\projetos\maurinsoft\ECG\ai\*"; DestDir: "{app}\ai"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "D:\projetos\maurinsoft\ECG\requirements.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "D:\projetos\maurinsoft\ECG\bin\v1.2\ECGMonitor_v1.2_Portable\instalar_dependencias_ia.bat"; DestDir: "{app}"; Flags: ignoreversion
Source: "D:\projetos\maurinsoft\ECG\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "D:\projetos\maurinsoft\ECG\bin\ECGMonitor_Portable\LEIA-ME.txt"; DestDir: "{app}"; Flags: ignoreversion isreadme

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"
Name: "{group}\Instalar Dependencias de IA (Python)"; Filename: "{app}\instalar_dependencias_ia.bat"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
