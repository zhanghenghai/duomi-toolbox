; 多秘工具箱 - Inno Setup 安装程序配置
; 此脚本由自动化打包工具使用

#define MyAppName "多秘工具箱"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "多秘工具箱团队"
#define MyAppURL "https://github.com/yourusername/duomi-tools"
#define MyAppExeName "flutter_tools.exe"

[Setup]
; 应用基本信息
AppId={{8F5C9A3B-2E4D-4C1A-9F7B-6D8E5A2C1B9F}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}

; 安装目录（默认安装到 D 盘，使用英文路径避免兼容性问题）
DefaultDirName=D:\DuomiTools
DefaultGroupName={#MyAppName}
AllowNoIcons=yes

; 输出设置
OutputDir=installer
OutputBaseFilename=FlutterTools_Setup
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/ultra64
SolidCompression=yes

; 平台设置
ArchitecturesInstallIn64BitMode=x64
ArchitecturesAllowed=x64

; 许可和信息
LicenseFile=
InfoBeforeFile=
InfoAfterFile=

; 界面设置
WizardStyle=modern
DisableWelcomePage=no
DisableProgramGroupPage=yes

[Languages]
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "quicklaunchicon"; Description: "{cm:CreateQuickLaunchIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked; OnlyBelowVersion: 6.1; Check: not IsAdminInstallMode

[Files]
; 复制所有发布文件
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

; 复制 C# 工具文件到主程序同级目录（与其他部件保持一致）
Source: "tools\EyeCareOverlay.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "tools\CatMode.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "tools\ScreenCaptureTool.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "tools\AudioPeakMeter.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "tools\WidgetContainer.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "tools\Web\*"; DestDir: "{app}\Web"; Flags: ignoreversion recursesubdirs createallsubdirs

; 复制 assets 文件夹（包含猫猫模式的 GIF 动画）
Source: "tools\assets\*"; DestDir: "{app}\assets"; Flags: ignoreversion recursesubdirs createallsubdirs

; 注意: 不要使用 "Flags: ignoreversion" 在任何共享系统文件上

[Icons]
; 开始菜单快捷方式
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"

; 桌面快捷方式
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

; 快速启动快捷方式
Name: "{userappdata}\Microsoft\Internet Explorer\Quick Launch\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: quicklaunchicon

[Run]
; 安装完成后运行应用
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; 卸载时删除的额外文件
Type: filesandordirs; Name: "{app}\data"

[Code]
// 自定义安装前检查
function InitializeSetup(): Boolean;
begin
  Result := True;
end;

// 检测是否已安装旧版本
function GetUninstallString(): String;
var
  sUnInstPath: String;
  sUnInstallString: String;
begin
  sUnInstPath := ExpandConstant('Software\Microsoft\Windows\CurrentVersion\Uninstall\{#emit SetupSetting("AppId")}_is1');
  sUnInstallString := '';
  if not RegQueryStringValue(HKLM, sUnInstPath, 'UninstallString', sUnInstallString) then
    RegQueryStringValue(HKCU, sUnInstPath, 'UninstallString', sUnInstallString);
  Result := sUnInstallString;
end;

// 卸载旧版本
function IsUpgrade(): Boolean;
begin
  Result := (GetUninstallString() <> '');
end;

// 升级安装提示
function UnInstallOldVersion(): Integer;
var
  sUnInstallString: String;
  iResultCode: Integer;
begin
  Result := 0;
  sUnInstallString := GetUninstallString();
  if sUnInstallString <> '' then begin
    sUnInstallString := RemoveQuotes(sUnInstallString);
    if Exec(sUnInstallString, '/SILENT /NORESTART /SUPPRESSMSGBOXES','', SW_HIDE, ewWaitUntilTerminated, iResultCode) then
      Result := 3
    else
      Result := 2;
  end else
    Result := 1;
end;

// 在安装前卸载旧版本
procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep=ssInstall) then
  begin
    if (IsUpgrade()) then
    begin
      UnInstallOldVersion();
    end;
  end;
end;

// 卸载前清理：关闭所有相关进程
function InitializeUninstall(): Boolean;
var
  ResultCode: Integer;
begin
  Result := True;
  
  // 关闭主程序
  Exec('taskkill', '/F /IM flutter_tools.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  
  // 关闭 WidgetContainer 进程
  Exec('taskkill', '/F /IM WidgetContainer.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  
  // 关闭其他 C# 工具进程
  Exec('taskkill', '/F /IM EyeCareOverlay.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill', '/F /IM CatMode.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill', '/F /IM ScreenCaptureTool.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill', '/F /IM AudioPeakMeter.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  
  // 等待进程完全退出
  Sleep(1000);
end;

// 卸载完成后清理注册表中的自启动项
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  ResultCode: Integer;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    // 删除自启动注册表项
    Exec('reg', 'delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "多秘工具箱" /f', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  end;
end;
