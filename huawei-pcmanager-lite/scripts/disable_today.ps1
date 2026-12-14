# disable_today.ps1
# Remove the "Smart Assistant / Today" card (IntelligentAssistant Prism module)
# while keeping the notification bar / control center UI intact.
# The DLL is NOT renamed - only its Prism startupLoaded flag is flipped to False,
# so MessageCenterUI still boots and the screenshot/camera cards keep working.
#
# Run with normal privileges; the script self-elevates via UAC:
#   & '<this script>'
# Click "Yes" on the UAC prompt to grant admin rights.

$ErrorActionPreference = 'Stop'

# Self-elevate: if not admin, relaunch via a UAC prompt and exit this instance.
# The user only needs to run this script normally and click "Yes" on the UAC dialog.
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

$cfg = 'C:\Program Files\Huawei\PCManager\MessageCenterUI.exe.config'
$needle = '<module assemblyFile="IntelligentAssistant.dll" moduleType="IntelligentAssistant.AssistantCard, IntelligentAssistant, Version=1.0.0.0, Culture=neutral, PublicKeyToken=null" moduleName="IntelligentAssistant" startupLoaded="True" />'
$repl   = $needle.Replace('startupLoaded="True"', 'startupLoaded="False"')

if (-not (Test-Path -LiteralPath $cfg)) { throw "Config not found: $cfg" }

# 1) backup
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$bak = "C:\ProgramData\DoubaoBackup\PCManager_lite_$stamp"
New-Item -ItemType Directory -Path $bak -Force | Out-Null
Copy-Item -LiteralPath $cfg -Destination (Join-Path $bak 'MessageCenterUI.exe.config.bak') -Force
"BACKUP=$bak"

# 2) stop processes that read the config at startup
'MessageCenterUI', 'PCManager' | ForEach-Object {
    Get-Process $_ -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
Start-Sleep 2

# 3) edit: flip startupLoaded for IntelligentAssistant ONLY (preserve original BOM)
$bytes = [IO.File]::ReadAllBytes($cfg)
$hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
$t = [IO.File]::ReadAllText($cfg, [Text.Encoding]::UTF8)
if ($t.Contains($needle)) {
    $t = $t.Replace($needle, $repl)
} elseif ($t.Contains($repl)) {
    'ALREADY_DISABLED'
} else {
    throw 'IntelligentAssistant module line not found; config unchanged.'
}

# 4) verify: the other two startup modules must stay True (keep notification UI)
foreach ($m in 'MessageTips', 'QuickAccess') {
    if ($t -notmatch ('assemblyFile="' + $m + '\.dll"[^>]*startupLoaded="True"')) {
        throw "Verify failed: $m no longer startupLoaded=True"
    }
}
if ($t -notmatch 'assemblyFile="IntelligentAssistant\.dll"[^>]*startupLoaded="False"') {
    throw 'Verify failed: IntelligentAssistant not False'
}

$enc = New-Object Text.UTF8Encoding($hasBom)
[IO.File]::WriteAllText($cfg, $t, $enc)
'CONFIG_WRITTEN'

# 5) restart services/UI
$svc = Get-Service MBAMainService -ErrorAction SilentlyContinue
if ($svc -and $svc.Status -ne 'Running') { Start-Service MBAMainService }
Start-Process 'C:\Program Files\Huawei\PCManager\PCManager.exe'
Start-Sleep 5
if (-not (Get-Process MessageCenterUI -ErrorAction SilentlyContinue)) {
    Start-Process 'C:\Program Files\Huawei\PCManager\MessageCenterUI.exe'
}
'RESTART_DONE'
