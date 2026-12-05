; ghostty.iss (lane B, 2026-11-23): the per-user installer of Ghostty for Windows, one per
; architecture, made by Inno Setup (6.7.4, pinned in the workflow) from the release's zip.
;
;   ISCC.exe /DVersion=<release tag> /DArch=x86_64|aarch64 /DSrc=<the zip's package folder>
;            /DOut=<output folder> installer\ghostty.iss
;
; Why Inno Setup, not WiX: a per-user install with no admin rights is its plain mode
; (PrivilegesRequired=lowest), a Start-menu shortcut takes an AppUserModelID in one line, Arm64
; is a first-class architecture, and it is one script for both; an MSI per user needs
; ALLUSERS/MSIINSTALLPERUSER care and WiX a .NET toolchain. The setup program itself is 32-bit
; x86: Windows 11 on Arm runs it by its x86 emulation; what it installs is native arm64.
;
; What it does, all per user (HKCU, %LOCALAPPDATA%), nothing for the machine:
;   - the zip's whole package in %LOCALAPPDATA%\Programs\Ghostty; an upgrade installs over it
;     (the same AppId), first emptying share\ and opengl\ so no file of an older release stays;
;   - Ghostty in the Start menu, with the AppUserModelID GhosttyForWindows.Ghostty: Windows
;     shows the app's own notifications (WinRT toasts) under that name;
;   - "Open Ghostty here" on a folder and a folder's background in Explorer;
;   - "Run in Ghostty" on the right-click menu of .ps1 .bat .cmd .py .sh (a verb beside the others:
;     the default one, double-click, is never touched), each with a runner that is installed;
;   - App Paths: `ghostty` in Win+R and in Explorer's address bar (there, in that folder);
;   - an entry in Settings > Apps (Apps & features), whose uninstaller removes all of the above.
;     It leaves the user's own files: the config and logs in %LOCALAPPDATA%\ghostty.
; Unsigned for now: SmartScreen shows "Windows protected your PC" (unknown publisher) on the
; first run of a downloaded setup; "More info" then "Run anyway" installs it.

#ifndef Version
  #define Version "0.0.0"
#endif
#ifndef Arch
  #define Arch "x86_64"
#endif
#ifndef Src
  #error Src: the folder with ghostty.exe (the release zip's package)
#endif
#ifndef Out
  #define Out "."
#endif
; The file version: numbers up to 65535 each, so 20261123.4 is given as 2026.11.23.4.
#ifndef FileVersion
  #define FileVersion "0.0.0.0"
#endif
#define AUMID "GhosttyForWindows.Ghostty"

[Setup]
; One AppId for both architectures: installing the other one replaces it.
AppId={{B571D04E-49C4-4A35-8733-ABF73170E79D}
AppName=Ghostty
AppVersion={#Version}
AppVerName=Ghostty {#Version} (unofficial Windows build)
AppPublisher=ghostty-release-kit (unofficial build)
AppPublisherURL=https://github.com/congzhangzh/ghostty-release-kit
AppSupportURL=https://github.com/congzhangzh/ghostty-release-kit/issues
AppUpdatesURL=https://github.com/congzhangzh/ghostty-release-kit/releases
AppComments=Ghostty, the terminal emulator, built for Windows. Not made by the Ghostty project.
VersionInfoVersion={#FileVersion}
VersionInfoProductTextVersion={#Version}
PrivilegesRequired=lowest
DefaultDirName={autopf}\Ghostty
DisableDirPage=auto
DisableProgramGroupPage=yes
DisableReadyPage=yes
UninstallDisplayName=Ghostty (unofficial Windows build)
UninstallDisplayIcon={app}\ghostty.exe
OutputDir={#Out}
OutputBaseFilename=ghostty-{#Version}-windows-{#Arch}-setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
SetupLogging=yes
; Explorer and the taskbar cache an exe's icon: an upgrade from a build without one (before
; 20261128.5) would keep the blank icon. Inno then sends SHChangeNotify(SHCNE_ASSOCCHANGED) at the end.
ChangesAssociations=yes
; A running Ghostty on an upgrade (the PO's decision, after the macOS app: its updater asks
; before it quits the app, and closing Ghostty ends the shells running in it):
;   - interactive: Inno's "Preparing to Install" page names it, says its shells will end, and the
;     user chooses to close it or not;
;   - silent (/SILENT, /VERYSILENT: CI, scripts, a package manager): nothing is closed; setup
;     stops with exit code 7 (Inno: Preparing to Install cannot proceed) and the log line "Ghostty is running; close it or pass
;     /FORCECLOSEAPPLICATIONS". With /FORCECLOSEAPPLICATIONS it is closed (forced).
CloseApplications=yes
RestartApplications=no
#if Arch == "aarch64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif

[InstallDelete]
; An upgrade: the resources and Mesa of the release before go first.
Type: filesandordirs; Name: "{app}\share"
Type: filesandordirs; Name: "{app}\opengl"

[Files]
Source: "{#Src}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{autoprograms}\Ghostty"; Filename: "{app}\ghostty.exe"; WorkingDir: "{%USERPROFILE}"; AppUserModelID: "{#AUMID}"; Comment: "Ghostty terminal (unofficial Windows build)"

[Registry]
; "Open Ghostty here": a folder, and the empty space of an open folder. %V is the folder; the
; "\." after it keeps a drive root ("C:\") from ending in \" (which the command line would read
; as an escaped quote), and changes nothing else.
Root: HKCU; Subkey: "Software\Classes\Directory\shell\GhosttyHere"; ValueType: string; ValueName: ""; ValueData: "Open Ghostty here"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Directory\shell\GhosttyHere"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""
Root: HKCU; Subkey: "Software\Classes\Directory\shell\GhosttyHere\command"; ValueType: string; ValueName: ""; ValueData: """{app}\ghostty.exe"" --working-directory=""%V\."""
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\GhosttyHere"; ValueType: string; ValueName: ""; ValueData: "Open Ghostty here"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\GhosttyHere"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\GhosttyHere\command"; ValueType: string; ValueName: ""; ValueData: """{app}\ghostty.exe"" --working-directory=""%V\."""
Root: HKCU; Subkey: "Software\Classes\Drive\shell\GhosttyHere"; ValueType: string; ValueName: ""; ValueData: "Open Ghostty here"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Drive\shell\GhosttyHere"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""
Root: HKCU; Subkey: "Software\Classes\Drive\shell\GhosttyHere\command"; ValueType: string; ValueName: ""; ValueData: """{app}\ghostty.exe"" --working-directory=""%V\."""

;
; "Run in Ghostty" (as `ghostty +setup` writes it, windows/setup.c): the script runs in a new Ghostty
; window in its folder (%W), which stays when it ends; its path goes to the runner as one argument.
; The runner is chosen here ([Code]); a script type with none installed gets no entry.
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.ps1\shell\GhosttyRun"; ValueType: string; ValueName: ""; ValueData: "Run in Ghostty"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.ps1\shell\GhosttyRun"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.ps1\shell\GhosttyRun\command"; ValueType: string; ValueName: ""; ValueData: "{code:RunCommand|ps1}"
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.bat\shell\GhosttyRun"; ValueType: string; ValueName: ""; ValueData: "Run in Ghostty"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.bat\shell\GhosttyRun"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.bat\shell\GhosttyRun\command"; ValueType: string; ValueName: ""; ValueData: "{code:RunCommand|bat}"
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.cmd\shell\GhosttyRun"; ValueType: string; ValueName: ""; ValueData: "Run in Ghostty"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.cmd\shell\GhosttyRun"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.cmd\shell\GhosttyRun\command"; ValueType: string; ValueName: ""; ValueData: "{code:RunCommand|cmd}"
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.py\shell\GhosttyRun"; ValueType: string; ValueName: ""; ValueData: "Run in Ghostty"; Flags: uninsdeletekey; Check: HasRunner('py')
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.py\shell\GhosttyRun"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""; Check: HasRunner('py')
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.py\shell\GhosttyRun\command"; ValueType: string; ValueName: ""; ValueData: "{code:RunCommand|py}"; Check: HasRunner('py')
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.sh\shell\GhosttyRun"; ValueType: string; ValueName: ""; ValueData: "Run in Ghostty"; Flags: uninsdeletekey; Check: HasRunner('sh')
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.sh\shell\GhosttyRun"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\ghostty.exe"""; Check: HasRunner('sh')
Root: HKCU; Subkey: "Software\Classes\SystemFileAssociations\.sh\shell\GhosttyRun\command"; ValueType: string; ValueName: ""; ValueData: "{code:RunCommand|sh}"; Check: HasRunner('sh')
; App Paths: `ghostty` in Win+R and Explorer's address bar starts this exe.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\App Paths\ghostty.exe"; ValueType: string; ValueName: ""; ValueData: "{app}\ghostty.exe"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\App Paths\ghostty.exe"; ValueType: string; ValueName: "Path"; ValueData: "{app}"

[Run]
Filename: "{app}\ghostty.exe"; Description: "Start Ghostty"; Flags: nowait postinstall skipifsilent

[Messages]
ApplicationsFound2=Ghostty is running and must be closed to update it. Closing it ends the shells and programs running in its windows. Setup can close it now, or you can close it yourself and click Next.

[Code]
// "Run in Ghostty": the runner of a script type ('ps1', 'bat', 'cmd', 'py', 'sh') and the
// arguments around the script's path, as windows/setup.c run_runner chooses them; '' when none
// is installed. Paths are written for the 64-bit (or arm64) Ghostty, so System32 is named as
// such, not as this 32-bit setup sees it.
function Runner(Kind: String; var Args: String): String;
var
  P, V: String;
begin
  Result := '';
  Args := '"%1"';
  if Kind = 'ps1' then begin
    Args := '-NoLogo -File "%1"';
    P := ExpandConstant('{commonpf64}\PowerShell\7\pwsh.exe');
    if FileExists(P) then Result := P
    else Result := ExpandConstant('{win}\System32\WindowsPowerShell\v1.0\powershell.exe');
  end else if (Kind = 'bat') or (Kind = 'cmd') then begin
    Args := '/d /c "%1"';
    Result := ExpandConstant('{win}\System32\cmd.exe');
  end else if Kind = 'py' then begin
    P := ExpandConstant('{win}\py.exe');
    if FileExists(P) then Result := P
    else begin
      P := ExpandConstant('{localappdata}\Programs\Python\Launcher\py.exe');
      if FileExists(P) then Result := P;
    end;
  end else if Kind = 'sh' then begin
    P := ExpandConstant('{commonpf64}\Git\bin\bash.exe');
    if FileExists(P) then Result := P
    else if RegQueryStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Lxss', 'DefaultDistribution', V) and (V <> '') then begin
      // bash -c 'exec bash "$(wslpath -u "$0")"' <the script>: the path is $0, never parsed as code.
      Args := '-e bash -c "exec bash \"$(wslpath -u \"$0\")\"" "%1"';
      Result := ExpandConstant('{win}\System32\wsl.exe');
    end;
  end;
end;

function HasRunner(Kind: String): Boolean;
var
  Args: String;
begin
  Result := Runner(Kind, Args) <> '';
end;

function RunCommand(Kind: String): String;
var
  Args, R: String;
begin
  R := Runner(Kind, Args);
  Result := '"' + ExpandConstant('{app}\ghostty.exe') + '" --working-directory="%W\." --wait-after-command=true -e "' + R + '" ' + Args;
end;

// Is a ghostty.exe of this install folder running? (Windows' process list, through WMI.)
function GhosttyRunning(): Boolean;
var
  Locator, Service, Found: Variant;
  Path: String;
begin
  Result := False;
  try
    Path := ExpandConstant('{app}\ghostty.exe');
    StringChangeEx(Path, '\', '\\', True);
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('.', 'root\CIMV2');
    Found := Service.ExecQuery('SELECT ProcessId FROM Win32_Process WHERE ExecutablePath = ''' + Path + '''');
    Result := Found.Count > 0;
  except
    Log('could not ask WMI whether Ghostty runs: ' + GetExceptionMessage);
  end;
end;

function ForceClose(): Boolean;
begin
  Result := Pos('/FORCECLOSEAPPLICATIONS', Uppercase(GetCmdTail)) > 0;
end;

// A silent upgrade never closes a running Ghostty unless asked to: it stops instead (exit 7).
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if WizardSilent and (not ForceClose) and GhosttyRunning then begin
    Result := 'Ghostty is running; close it or pass /FORCECLOSEAPPLICATIONS';
    Log(Result);
  end;
end;
