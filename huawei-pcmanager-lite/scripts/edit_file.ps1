param(
    [Parameter(Mandatory=$true)][string]$Path,
    [Parameter(Mandatory=$true)][hashtable]$Pairs,
    [string]$BackupName = 'pcmanager',
    [string]$Encoding = 'utf8',
    [string]$ElevatedArgsFile = ''
)

# 以管理员身份运行本脚本。备份后做精确文本替换，保持原编码（UTF-8 无 BOM / 有 BOM）。
$ErrorActionPreference = 'Stop'

# 自提权：非管理员则把参数序列化到临时文件，再 -Verb RunAs 重启自己弹 UAC。
# 提权进程用 -ElevatedArgsFile 读回参数，避免 hashtable / 中文经命令行转义出错。
$winIdentity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$winPrincipal = New-Object Security.Principal.WindowsPrincipal($winIdentity)
if (-not $winPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -and -not $ElevatedArgsFile) {
    $self = $MyInvocation.MyCommand.Path
    $argFile = Join-Path $env:TEMP ('pcm_edit_' + [guid]::NewGuid().ToString('N') + '.xml')
    $PSBoundParameters | Export-Clixml -LiteralPath $argFile -Force
    Start-Process powershell.exe -Verb RunAs -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $self + '"'),
        '-ElevatedArgsFile', ('"' + $argFile + '"')
    )
    'Elevation requested - please click Yes on the UAC prompt.'
    exit
}
if ($ElevatedArgsFile) {
    if (-not (Test-Path -LiteralPath $ElevatedArgsFile)) { throw "提权参数文件丢失: $ElevatedArgsFile" }
    $saved = Import-Clixml -LiteralPath $ElevatedArgsFile
    $Path  = $saved['Path']
    $Pairs = $saved['Pairs']
    if ($saved.Contains('BackupName')) { $BackupName = $saved['BackupName'] }
    if ($saved.Contains('Encoding'))   { $Encoding   = $saved['Encoding'] }
    Remove-Item -LiteralPath $ElevatedArgsFile -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path -LiteralPath $Path)) { throw "文件不存在: $Path" }

$bakRoot = 'C:\ProgramData\DoubaoBackup'
$bakDir = Join-Path $bakRoot $BackupName
if (-not (Test-Path -LiteralPath $bakDir)) { New-Item -ItemType Directory -Path $bakDir -Force | Out-Null }

$name = Split-Path -Leaf $Path
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
Copy-Item -LiteralPath $Path -Destination (Join-Path $bakDir "$name.$stamp.bak") -Force
$firstBak = Join-Path $bakDir "$name.bak"
if (-not (Test-Path -LiteralPath $firstBak)) { Copy-Item -LiteralPath $Path -Destination $firstBak -Force }

$bytes = [IO.File]::ReadAllBytes($Path)
$hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
$text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)

$changed = 0
foreach ($k in $Pairs.Keys) {
    $from = [string]$k
    $to = [string]$Pairs[$k]
    $count = ([regex]::Matches($text, [regex]::Escape($from))).Count
    if ($count -eq 0) {
        Write-Warning "未找到待替换片段: $from"
        continue
    }
    $text = $text.Replace($from, $to)
    $changed += $count
    Write-Output ("替换 {0} 处: {1}" -f $count, $from.Substring(0, [Math]::Min(60, $from.Length)))
}

if ($changed -eq 0) { throw '没有任何替换生效，文件未写入。请检查片段是否与当前版本一致。' }

$enc = New-Object Text.UTF8Encoding($hasBom)
try {
    [IO.File]::WriteAllText($Path, $text, $enc)
} catch {
    throw "写入失败（可能被管家占用，先关闭 PCManager.exe 再试）: $($_.Exception.Message)"
}

Write-Output "已写入 $Path（共 $changed 处），备份在 $bakDir"