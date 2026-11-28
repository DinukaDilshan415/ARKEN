; Inno Setup script for the ARKEN Windows installer.
;
; Build the app first, then compile this script (see docs/release.md):
;   flutter build windows --release
;   iscc windows\installer\arken.iss /DAppVersion=1.0.0 ^
;        /DVCRuntimeDir="<VS>\VC\Redist\MSVC\<ver>\x64\Microsoft.VC145.CRT"
;
; Output: build\installer\ARKEN-Setup-<version>.exe

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef VCRuntimeDir
  #error Pass /DVCRuntimeDir=<folder containing vcruntime140.dll> (see docs/release.md)
#endif

#define AppName "ARKEN"
#define AppPublisher "ARKEN"
#define AppExeName "arken.exe"
#define BuildDir "..\..\build\windows\x64\runner\Release"

[Setup]
; Keep this AppId forever: Windows uses it to recognise upgrades.
AppId={{820385AD-120B-44C8-8FF4-05870DF6702D}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppComments=Personal Digital Vault - local-only, encrypted
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
; Per-user install by default (no admin prompt); users can choose all users.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..\..\build\installer
OutputBaseFilename=ARKEN-Setup-{#AppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExeName}
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Close a running ARKEN before upgrading.
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; The Flutter release bundle: arken.exe, flutter_windows.dll, plugin DLLs
; (libsodium, SQLCipher, PDFium…) and the data\ folder.
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; Microsoft C++ runtime, deployed app-locally (Flutter's bundle omits it).
Source: "{#VCRuntimeDir}\msvcp140.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#VCRuntimeDir}\vcruntime140.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#VCRuntimeDir}\vcruntime140_1.dll"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

; Uninstalling removes the program only. The encrypted vault in
; %APPDATA%\com.arkenvault\arken is deliberately kept, so an uninstall or
; reinstall never destroys the user's data.
