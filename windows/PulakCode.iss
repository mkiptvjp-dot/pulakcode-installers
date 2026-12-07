; PulakCode installer for Windows (Inno Setup 6)
; Compile with: iscc windows\PulakCode.iss   -> dist\PulakCode-Setup.exe

#define MyAppName "PulakCode"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "PulakAI"

[Setup]
AppId={{4A533153-E5DE-48D4-9486-1073BDE716BB}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\PulakCode
DisableProgramGroupPage=yes
DisableDirPage=no
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=PulakCode-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Files]
Source: "install-opencode.ps1"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autodesktop}\PulakCode"; Filename: "{app}\PulakCode.cmd"; WorkingDir: "{app}"
Name: "{autoprograms}\PulakCode"; Filename: "{app}\PulakCode.cmd"; WorkingDir: "{app}"

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\install-opencode.ps1"" -ApiKey ""{code:GetApiKey}"""; StatusMsg: "Installing OpenCode and configuring PulakAI..."; Flags: runhidden waituntilterminated

[Code]
var
  ApiKeyPage: TInputQueryWizardPage;

procedure InitializeWizard();
begin
  ApiKeyPage := CreateInputQueryPage(wpSelectDir,
    'PulakAI Account Setup',
    'Connect your PulakAI account',
    'Enter your PulakAI Virtual Key, or leave it blank to configure it later.');
  ApiKeyPage.Add('PulakAI Virtual Key (sk-bf-...):', True);
end;

function GetApiKey(Param: String): String;
begin
  Result := Trim(ApiKeyPage.Values[0]);
end;

[UninstallDelete]
Type: files; Name: "{app}\PulakCode.cmd"
