#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef AppVersionMajor
  #define AppVersionMajor "0"
#endif
#ifndef AppVersionMinor
  #define AppVersionMinor "0"
#endif
#ifndef AppVersionPatch
  #define AppVersionPatch "0"
#endif
#ifndef AppVersionBuild
  #define AppVersionBuild "0"
#endif

[Setup]
AppId={{29950A94-3C8D-4043-9E00-36AB69F78042}
AppName=Thronic
AppVersion={#AppVersion}
AppVerName=Thronic {#AppVersion}
AppPublisher=Thronic
VersionInfoVersion={#AppVersionMajor}.{#AppVersionMinor}.{#AppVersionPatch}.{#AppVersionBuild}
VersionInfoProductName=Thronic
VersionInfoDescription=Thronic Setup
VersionInfoCopyright=Thronic
SourceDir=..
OutputDir=deployment
OutputBaseFilename=ThronicSetup
SetupIconFile=res\Thronic.ico
UninstallDisplayName=Thronic
UninstallDisplayIcon={app}\Thronic.exe
WizardStyle=modern
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
DefaultDirName={code:DefaultInstallDir}
DirExistsWarning=no
DisableProgramGroupPage=yes
ArchitecturesInstallIn64BitMode=win64
CloseApplications=force
RestartApplications=no
; Uninstall removes the associations Thronic registers at runtime, so Explorer has to reload them.
ChangesAssociations=yes
Compression=lzma2/ultra64
SolidCompression=yes
LZMAUseSeparateProcess=yes
LZMANumBlockThreads=4
; The default block is 4x the dictionary (256 MB), which would leave two of the four threads idle.
LZMABlockSize=118784

[Messages]
SelectDirBrowseLabel=To continue, click Next. If the folder you choose is not named Thronic, Setup creates a Thronic folder inside it, so uninstalling only ever removes Thronic's own folder.

[Files]
Source: "deployment\windows-amd64\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion; Check: IsX64OS; MinVersion: 10.0.17763
Source: "deployment\windowslegacy-amd64\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion; Check: IsX64OS; OnlyBelowVersion: 10.0.17763
Source: "deployment\windows-arm64\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion; Check: IsArm64
Source: "deployment\windowslegacy-386\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion; Check: IsX86OS

[Icons]
Name: "{autoprograms}\Thronic"; Filename: "{app}\Thronic.exe"
Name: "{autodesktop}\Thronic"; Filename: "{app}\Thronic.exe"

[Registry]
Root: HKA; Subkey: "Software\Thronic"; ValueType: string; ValueName: "InstallPath"; ValueData: "{app}"; Flags: uninsdeletekey

[UninstallDelete]
Type: files; Name: "{app}\updater.old"

[Run]
Filename: "{app}\Thronic.exe"; Description: "{cm:LaunchProgram,Thronic}"; Flags: postinstall nowait skipifsilent

[UninstallRun]
; Removes this user's elevated-core task and protected ThronicCore copy; asks for UAC only when there is one.
Filename: "{app}\Thronic.exe"; Parameters: "--elevated-helper uninstall"; Flags: runhidden waituntilterminated; RunOnceId: "RevokeCoreElevation"

[Code]
const
  LegacyUninstall = 'Microsoft\Windows\CurrentVersion\Uninstall\Thronic';

var
  DeleteUserData: Boolean;

// The NSIS installer was 32-bit, so on 64-bit Windows its HKLM keys sit under WOW6432Node of this installer's 64-bit view.
function LegacyKey(const SubKey: String): String;
begin
  if IsAdminInstallMode and Is64BitInstallMode then
    Result := 'Software\WOW6432Node\' + SubKey
  else
    Result := 'Software\' + SubKey;
end;

function LegacyValue(const SubKey, Name: String; var Value: String): Boolean;
begin
  if IsAdminInstallMode then
    Result := RegQueryStringValue(HKEY_LOCAL_MACHINE, LegacyKey(SubKey), Name, Value)
  else
    Result := RegQueryStringValue(HKEY_CURRENT_USER, LegacyKey(SubKey), Name, Value);
  Result := Result and (Value <> '');
end;

function SameAsApp(const Dir: String): Boolean;
begin
  Result := CompareText(RemoveBackslashUnlessRoot(Dir), RemoveBackslashUnlessRoot(ExpandConstant('{app}'))) = 0;
end;

// An NSIS install keeps its folder, since Thronic's config lives next to the exe.
function DefaultInstallDir(Param: String): String;
begin
  if LegacyValue('Thronic', 'InstallPath', Result) then
    Exit;
  if IsAdminInstallMode then
    Result := ExpandConstant('{autopf}\Thronic')
  else
    Result := ExpandConstant('{localappdata}\Thronic');
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Dir, Probe: String;
  Created: Boolean;
begin
  Result := True;
  if CurPageID <> wpSelectDir then
    Exit;
  Dir := RemoveBackslashUnlessRoot(WizardDirValue);
  // Uninstalling can delete <dir>\config, so Thronic must get a folder of its own.
  if CompareText(ExtractFileName(Dir), 'Thronic') <> 0 then
  begin
    Dir := AddBackslash(Dir) + 'Thronic';
    WizardForm.DirEdit.Text := Dir;
  end;
  if IsAdminInstallMode then
    Exit;
  Created := not DirExists(Dir);
  Probe := AddBackslash(Dir) + '.thronic-write-test';
  Result := ForceDirectories(Dir) and SaveStringToFile(Probe, '', False);
  DeleteFile(Probe);
  if Created then
    RemoveDir(Dir);
  if not Result then
    SuppressibleMsgBox('You do not have permission to install to "' + Dir + '".' + #13#10#13#10 +
      'Choose a different folder, or restart Setup and choose to install for all users.', mbError, MB_OK, IDOK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Dir: String;
begin
  if CurStep <> ssPostInstall then
    Exit;
  // Otherwise the NSIS installer's Apps & Features entry and uninstall.exe outlive the migration and remove these files.
  if LegacyValue(LegacyUninstall, 'InstallLocation', Dir) and SameAsApp(Dir) then
    if IsAdminInstallMode then
      RegDeleteKeyIncludingSubkeys(HKEY_LOCAL_MACHINE, LegacyKey(LegacyUninstall))
    else
      RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER, LegacyKey(LegacyUninstall));
  DeleteFile(ExpandConstant('{app}\uninstall.exe'));
end;

procedure StopThronic;
var
  Locator, Service, Processes, Process: Variant;
  Prefix, ExePath: String;
  I: Integer;
  Stopped: Boolean;
begin
  Prefix := Lowercase(AddBackslash(ExpandConstant('{app}')));
  Stopped := False;
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('.', 'root\CIMV2');
    Processes := Service.ExecQuery('SELECT * FROM Win32_Process WHERE Name = ''Thronic.exe'' OR Name = ''ThronicCore.exe''');
    for I := 0 to Processes.Count - 1 do
    begin
      Process := Processes.ItemIndex(I);
      if not VarIsNull(Process.ExecutablePath) then
      begin
        // Pascal Script converts a Variant to String on assignment, but not when passed as a String parameter.
        ExePath := Process.ExecutablePath;
        if Pos(Prefix, Lowercase(ExePath)) = 1 then
        begin
          Process.Terminate(0);
          Stopped := True;
        end;
      end;
    end;
  except
    Log('Could not stop Thronic: ' + GetExceptionMessage);
  end;
  if Stopped then
    Sleep(1000);
end;

// Thronic writes these at runtime; an entry that points at another copy by now belongs to that copy.
function PointsAtApp(const SubKey: String): Boolean;
var
  Command: String;
begin
  Result := RegQueryStringValue(HKEY_CURRENT_USER, SubKey + '\shell\open\command', '', Command) and
    (Pos(Lowercase(ExpandConstant('{app}\Thronic.exe')), Lowercase(Command)) > 0);
end;

procedure RemoveOpenWith(const Ext: String);
begin
  RegDeleteValue(HKEY_CURRENT_USER, 'Software\Classes\' + Ext + '\OpenWithProgids', 'Thronic.Config');
end;

procedure RemoveAssociations;
begin
  if PointsAtApp('Software\Classes\thronic') then
    RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER, 'Software\Classes\thronic');
  if PointsAtApp('Software\Classes\Applications\Thronic.exe') then
    RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER, 'Software\Classes\Applications\Thronic.exe');
  if not PointsAtApp('Software\Classes\Thronic.Config') then
    Exit;
  RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER, 'Software\Classes\Thronic.Config');
  RemoveOpenWith('.json');
  RemoveOpenWith('.conf');
  RemoveOpenWith('.yaml');
  RemoveOpenWith('.yml');
  // Claimed before 1.3.
  RemoveOpenWith('.ini');
  RemoveOpenWith('.txt');
end;

// Thronic writes these to HKLM when it runs elevated, so a per-user uninstall lacks the rights to remove them.
procedure RemoveCrashDumpKey(const ExeName: String);
var
  SubKey, Folder: String;
begin
  SubKey := 'SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps\' + ExeName;
  if not RegQueryStringValue(HKEY_LOCAL_MACHINE, SubKey, 'DumpFolder', Folder) then
    Exit;
  Folder := Lowercase(AddBackslash(Folder));
  if (Pos(Lowercase(AddBackslash(ExpandConstant('{app}'))), Folder) = 1) or
     (Pos(Lowercase(ExpandConstant('{localappdata}\Thronic\')), Folder) = 1) then
    RegDeleteKeyIncludingSubkeys(HKEY_LOCAL_MACHINE, SubKey);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  App: String;
begin
  App := ExpandConstant('{app}');
  if CurUninstallStep = usUninstall then
  begin
    StopThronic;
    RemoveAssociations;
    RemoveCrashDumpKey('Thronic.exe');
    RemoveCrashDumpKey('ThronicCore.exe');
    DeleteUserData := SuppressibleMsgBox('Also delete your Thronic profiles, settings and logs?' + #13#10#13#10 +
      'Choose No if you plan to reinstall Thronic later and want to keep them.', mbConfirmation, MB_YESNO, IDYES) = IDYES;
  end
  else if (CurUninstallStep = usPostUninstall) and DeleteUserData then
  begin
    if FileExists(App + '\config\thronic.db') then
      DelTree(App + '\config', True, True, True);
    // Where Thronic keeps its config when its own folder is not writable (Qt's AppConfigLocation).
    DelTree(ExpandConstant('{localappdata}\Thronic\config'), True, True, True);
    RemoveDir(ExpandConstant('{localappdata}\Thronic'));
    DelTree(ExpandConstant('{userappdata}\Thronic'), True, True, True);
    RemoveDir(App);
  end;
end;
