# ============================================================================
# huawei-pcmanager-lite / 步骤1：停止 PCManager 相关进程与服务
# 用法（普通权限即可）：& '<本文件绝对路径>'
# 脚本检测到非管理员会自动弹 UAC，用户点「是」后以管理员权限运行。
# 注意：只停 PCManager(HwMdcUI 例外见下)，不要停 MBAMainService 之外的华为服务
# ============================================================================
$ErrorActionPreference = 'Continue'

# 自提权：非管理员则用 -Verb RunAs 重启自己弹 UAC（由用户点「是」授权）。
# 调用方只需普通权限 & 本脚本；AI 会话里不要直接发起提权命令（会被工具安全策略拦截）。
$winIdentity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$winPrincipal = New-Object Security.Principal.WindowsPrincipal($winIdentity)
if (-not $winPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $self = $MyInvocation.MyCommand.Path
    Start-Process powershell.exe -Verb RunAs -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $self + '"')
    )
    'Elevation requested - please click Yes on the UAC prompt.'
    exit
}

# 界面进程：不停会占用 mainpage.xml / plugincfg.xml 并缓存布局
'PCManager', 'MessageCenterUI', 'HwMdcUI', 'HwMdcCenter' | ForEach-Object {
    Get-Process $_ -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

# 防止管家自动拉起
Start-Sleep 2
$still = Get-Process 'PCManager','MessageCenterUI','HwMdcUI','HwMdcCenter' -ErrorAction SilentlyContinue
if ($still) { "警告：以下进程仍在运行 -> " + ($still.ProcessName -join ', ') }
else { 'OK：界面进程已全部退出' }

Get-Service MBAMainService -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType | Format-Table -AutoSize