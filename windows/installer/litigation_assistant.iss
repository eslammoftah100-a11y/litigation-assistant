; برنامج تثبيت «مساعد الدعاوى» لويندوز (Inno Setup 6)
; إعداد وتصميم: إسلام مفتاح — جميع الحقوق محفوظة
; يُبنى آلياً: iscc /DAppVersion=... /DOutName=... litigation_assistant.iss

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#ifndef OutName
  #define OutName "Litigation-Assistant-Setup"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#define AppTitle "مساعد الدعاوى"

[Setup]
AppId={{3B6E2A10-5C4D-4F2B-9E61-7A1E5D0C2026}
AppName={#AppTitle}
AppVersion={#AppVersion}
AppVerName={#AppTitle} {#AppVersion}
AppPublisher=Eslam Moftah
AppCopyright=© 2026 Eslam Moftah
VersionInfoCompany=Eslam Moftah
VersionInfoProductName=Litigation Assistant
VersionInfoCopyright=© 2026 Eslam Moftah
DefaultDirName={autopf}\Litigation Assistant
DefaultGroupName={#AppTitle}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..\..\build\installer
OutputBaseFilename={#OutName}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\litigation_assistant.exe
UninstallDisplayName={#AppTitle}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ShowLanguageDialog=no

[Languages]
Name: "arabic"; MessagesFile: "compiler:Languages\Arabic.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppTitle}"; Filename: "{app}\litigation_assistant.exe"
Name: "{group}\{cm:UninstallProgram,{#AppTitle}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppTitle}"; Filename: "{app}\litigation_assistant.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\litigation_assistant.exe"; Description: "{cm:LaunchProgram,{#AppTitle}}"; Flags: nowait postinstall skipifsilent
