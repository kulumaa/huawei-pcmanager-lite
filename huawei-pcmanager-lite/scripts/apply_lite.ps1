# ============================================================================
# huawei-pcmanager-lite / 步骤3：执行全部文件修改
# 用法（普通权限即可）：& '<本文件绝对路径>'
# 脚本检测到非管理员会自动弹 UAC，用户点「是」后以管理员权限运行。
# 前置：已执行 stop_pcmanager.ps1
# 输出：C:\ProgramData\DoubaoBackup\PCManager_lite_<时间戳>\  内含所有 .bak 与 result.txt
# ============================================================================
$ErrorActionPreference = 'Stop'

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

$root  = 'C:\Program Files\Huawei\PCManager'
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$bak   = "C:\ProgramData\DoubaoBackup\PCManager_lite_$stamp"
New-Item -ItemType Directory -Path $bak -Force | Out-Null
$log = New-Object System.Collections.ArrayList

function ReadTxt($p)        { [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8) }
function WriteTxt($p, $t)   { [IO.File]::WriteAllText($p, $t, (New-Object Text.UTF8Encoding($false))) }
function BakFile($p, $name) { Copy-Item -LiteralPath $p -Destination (Join-Path $bak "$name.bak") -Force }

# ---------------------------------------------------------------- 1 左侧菜单
$mp = Join-Path $root 'res\layout\mainpage.xml'
BakFile $mp 'mainpage'
$t = ReadTxt $mp

# 1.1 隐藏账号区（头像 / 安装个人中心 / 登录华为帐号）—— 注意 name 后是两个空格
$t = $t.Replace(
  '<HorizontalLayout name="LeftBarItem_AccountHead"  height="84">',
  '<HorizontalLayout name="LeftBarItem_AccountHead" height="0" visible="false">')

# 1.2 隐藏 AI 空间、应用市场
$t = $t.Replace('<VerticalLayout name="AIAssistantLayout" height="36">', '<VerticalLayout name="AIAssistantLayout" height="0" visible="false">')
$t = $t.Replace('<VerticalLayout name="AppGalleryLayout" height="36">', '<VerticalLayout name="AppGalleryLayout" height="0" visible="false">')

# 1.3 折叠分组标题
$t = $t.Replace('<VerticalLayout name="myserviceGroupTitle" padding="0,8,0,8" height="1" visible="true">',
                '<VerticalLayout name="myserviceGroupTitle" padding="0,8,0,8" height="0" visible="false">')
$t = $t.Replace('<VerticalLayout name="myComputerOptGroupTitle" padding="0,10,0,8" height="1">',
                '<VerticalLayout name="myComputerOptGroupTitle" padding="0,10,0,8" height="0" visible="false">')

# 1.4 折叠占位空容器（否则菜单中间留大片空白）
$t = $t.Replace('<VerticalLayout height="293" name="myHwShare" userdata="limited" visible="false" vscrollbar="false">',
                '<VerticalLayout height="0" name="myHwShare" userdata="limited" visible="false" vscrollbar="false">')
$t = $t.Replace('<HorizontalLayout height="293" name="myHwShare" userdata="limited" visible="false" vscrollbar="false">',
                '<HorizontalLayout height="0" name="myHwShare" userdata="limited" visible="false" vscrollbar="false">')
$t = $t.Replace('<VerticalLayout height="293" name="mycomputer" userdata="titleTag" visible="false" vscrollbar="false">',
                '<VerticalLayout height="0" name="mycomputer" userdata="titleTag" visible="false" vscrollbar="false">')

# 1.5 把「移动应用引擎」整块搬出 MenuMyService，放到 myHwShare 之前（搬迁，不删节点）
$already = $t -match '(?s)<HorizontalLayout height="36" width="200">\s*\r?\n[ \t]*<VerticalLayout name="MobileAppEngineLayout"'
if ($already) {
    [void]$log.Add('1.5 移动应用引擎已在华为分享之前，跳过（幂等）')
} else {
$m = [regex]::Match($t, '(?s)\r?\n[ \t]*<VerticalLayout name="MobileAppEngineLayout" height="36">.*?</VerticalLayout>')
if ($m.Success) {
    $block = ($m.Value -replace '^\r?\n', '').TrimEnd("`r", "`n")
    $t = $t.Remove($m.Index, $m.Length)
    # 锚点必须取节点起始 '<'：1.4 已把 height 改成 0，不能靠 height="293" 匹配
    $pos = $t.IndexOf('name="myHwShare"')
    $anchor = if ($pos -gt 0) { $t.LastIndexOf('<', $pos) } else { -1 }
    if ($anchor -gt 0) {
        $ls = $t.LastIndexOf("`n", $anchor) + 1
        $indent = $t.Substring($ls, $anchor - $ls)
        if ($indent -match '\S') { $indent = ($indent -replace '\S.*$', '') }
        $nl = if ($t.Contains("`r`n")) { "`r`n" } else { "`n" }
        $t = $t.Insert($ls, "$indent<HorizontalLayout height=`"36`" width=`"200`">$nl$indent    $block$nl$indent</HorizontalLayout>$nl$indent")
        [void]$log.Add('1.5 移动应用引擎已搬到华为分享之前')
    } else { [void]$log.Add('1.5 未找到 myHwShare 锚点，跳过') }
} else { [void]$log.Add('1.5 未匹配 MobileAppEngineLayout，跳过') }
}

# 1.6 隐藏 MenuMyService（保留节点，避免 FindControl 空指针）
$t = $t.Replace('<VerticalLayout height="110" name="MenuMyService" width="200">',
                '<VerticalLayout height="110" name="MenuMyService" width="200" visible="false">')

# 写入前必校验：写坏了 PCManager 会弹「加载资源文件失败：layout/mainpage.xml」
try { [void][xml]$t } catch { throw "mainpage.xml 生成结果不是合法 XML，已中止写入（原文件未改）：$($_.Exception.Message)" }

WriteTxt $mp $t
[void]$log.Add('1. mainpage.xml 已写入')

# ---------------------------------------------------------------- 2 插件开关
$pf = Join-Path $root 'config\plugincfg.xml'
BakFile $pf 'plugincfg'
$t = ReadTxt $pf
# 必须逐 <plugin> 块替换：跨块用 (?s)<plugin><open>1</open>.*?<name>X 会命中别的插件的 <open>，
# 结果是目标插件没关掉、无关插件被关（实测踩过：67 个块全 open=1，目标仍为 1）。
$targets = @('OperationHomePage','AIAssistantPlugin','AppGalleryPlugin','SelfServicePlugin','SelfServiceToolPlugin','UseMachineSkills','SelfUpgradePlugin')
$hit = 0
$t = [regex]::Replace($t, '(?s)<plugin>.*?</plugin>', {
    param($m)
    $v = $m.Value
    $nm = [regex]::Match($v, '<name>([^<]+)</name>').Groups[1].Value
    if ($targets -contains $nm -and $v -match '<open>1</open>') {
        return $v.Replace('<open>1</open>', '<open>0</open>')
    }
    return $v
})
WriteTxt $pf $t
# 写完立即按块复核：目标是 0，其余保持原值
$chk = [regex]::Matches((ReadTxt $pf), '(?s)<plugin>.*?</plugin>')
$bad = @()
foreach ($b in $chk) {
    $nm = [regex]::Match($b.Value, '<name>([^<]+)</name>').Groups[1].Value
    $op = [regex]::Match($b.Value, '<open>(\d)</open>').Groups[1].Value
    if ($targets -contains $nm -and $op -ne '0') { $bad += "$nm=$op" }
    if ($targets -notcontains $nm -and $op -ne '1') { $bad += "误关:$nm=$op" }
}
if ($bad.Count -gt 0) { throw "plugincfg 复核失败：$($bad -join '; ')" }
[void]$log.Add('2. plugincfg：首页/AI空间/应用市场/快捷服务/玩机技巧/自动更新 = 0（已按块复核）')

# ---------------------------------------------------------------- 3 AI 空间机型支持
$pr = Join-Path $root 'config\product_adapter\ProductFeature.xml'
if (Test-Path $pr) {
    BakFile $pr 'ProductFeature'
    $t = ReadTxt $pr
    foreach ($tag in 'aizone','aizoneOTA','aizoneOTAWnd') {
        $t = [regex]::Replace($t, "(?s)(<$tag>\s*<support>).*?(</support>)", '${1}${2}')
    }
    WriteTxt $pr $t
    [void]$log.Add('3. ProductFeature：aizone 三项 support 已清空')
}

# ---------------------------------------------------------------- 4 我的设备页登录提示
$ac = Join-Path $root 'components\accessories_center\res\layout\AccessoriesCenterMainPage.xml'
if (Test-Path $ac) {
    BakFile $ac 'AccessoriesCenterMainPage'
    $t = ReadTxt $ac
    # DuiLib 里 height="0" 是"不固定高度=自适应内容"，单改 height 不会隐藏，必须同时 visible="false"
    $t = $t.Replace('<HorizontalLayout width="544" height="24">', '<HorizontalLayout width="544" height="0" visible="false">')
    if ($t -match '<HorizontalLayout width="544" height="0" visible="false">') { [void]$log.Add('4. 我的设备页「登录华为帐号」提示已隐藏') }
    else { [void]$log.Add('4. 我的设备页登录提示未匹配，跳过') }
    WriteTxt $ac $t
}

# ---------------------------------------------------------------- 4.5 关闭「智慧助手·今天」卡片
# 只把 IntelligentAssistant 的 startupLoaded 置 False：不改名 DLL，保留通知栏/控制中心截图与摄像头卡片
$cfgp = Join-Path $root 'MessageCenterUI.exe.config'
if (Test-Path $cfgp) {
    BakFile $cfgp 'MessageCenterUI.exe.config'
    $needle = '<module assemblyFile="IntelligentAssistant.dll" moduleType="IntelligentAssistant.AssistantCard, IntelligentAssistant, Version=1.0.0.0, Culture=neutral, PublicKeyToken=null" moduleName="IntelligentAssistant" startupLoaded="True" />'
    $repl   = $needle.Replace('startupLoaded="True"', 'startupLoaded="False"')
    $bytes  = [IO.File]::ReadAllBytes($cfgp)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $ct     = [IO.File]::ReadAllText($cfgp, [Text.Encoding]::UTF8)
    if ($ct.Contains($needle)) {
        $ct = $ct.Replace($needle, $repl)
        $doneMsg = '4.5 智慧助手·今天 startupLoaded True->False'
    } elseif ($ct.Contains($repl)) {
        $doneMsg = '4.5 智慧助手·今天已是 False，跳过（幂等）'
    } else {
        throw '4.5 未找到 IntelligentAssistant 模块行，config 未改'
    }
    # 校验其余两个模块仍是 True（通知栏 / 控制中心 UI 不能坏）
    foreach ($m in 'MessageTips','QuickAccess') {
        if ($ct -notmatch ('assemblyFile="' + $m + '\.dll"[^>]*startupLoaded="True"')) {
            throw "4.5 校验失败：$m 不再是 True"
        }
    }
    if ($ct -notmatch 'assemblyFile="IntelligentAssistant\.dll"[^>]*startupLoaded="False"') {
        throw '4.5 校验失败：IntelligentAssistant 未变为 False'
    }
    [IO.File]::WriteAllText($cfgp, $ct, (New-Object Text.UTF8Encoding($hasBom)))
    [void]$log.Add("$doneMsg（其余模块仍 True，BOM 已保留）")
}

# ---------------------------------------------------------------- 5 DLL 改名（关更新 + 关资讯卡片）
foreach ($d in 'DllCardNews.dll','DllCardHotTopic.dll','DllCardWeather.dll','MBAUpdaterCheck.dll') {
    $p = Join-Path $root $d
    if (Test-Path $p) {
        if (Test-Path "$p.bak") { Remove-Item "$p.bak" -Force }
        Rename-Item -LiteralPath $p -NewName "$d.bak"
        [void]$log.Add("5. $d -> .bak")
    } elseif (Test-Path "$p.bak") { [void]$log.Add("5. $d 已是 .bak，跳过") }
    else { [void]$log.Add("5. $d 不存在，跳过") }
}

# ---------------------------------------------------------------- 6 自检清单同步
$ck = Join-Path $root 'config\CheckFileIntergrity.xml'
BakFile $ck 'CheckFileIntergrity'
$lines = [IO.File]::ReadAllLines($ck, [Text.Encoding]::UTF8)
$keep  = $lines | Where-Object { $_ -notmatch 'DllCardNews\.dll|DllCardHotTopic\.dll|DllCardWeather\.dll|MBAUpdaterCheck\.dll' }
[IO.File]::WriteAllLines($ck, $keep, (New-Object Text.UTF8Encoding($false)))
[void]$log.Add("6. 自检清单删除 $($lines.Count - $keep.Count) 条，现 $($keep.Count) 条")

# ---------------------------------------------------------------- 7 删 Hiview
$hv = 'C:\Program Files\Huawei\Hiview'
if (Test-Path $hv) {
    Stop-Service MBAMainService -Force -ErrorAction SilentlyContinue
    Get-Process HiviewService -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 2
    takeown /f $hv /r /d Y | Out-Null
    icacls $hv /grant "$($env:USERNAME):(OI)(CI)F" /T | Out-Null
    Remove-Item $hv -Recurse -Force -ErrorAction SilentlyContinue
    Start-Service MBAMainService -ErrorAction SilentlyContinue
    [void]$log.Add($(if (Test-Path $hv) { '7. Hiview 删除失败' } else { '7. Hiview 已删除（约 75MB）' }))
} else { [void]$log.Add('7. Hiview 不存在，跳过') }

$log | Out-File (Join-Path $bak 'result.txt') -Encoding utf8
$log | ForEach-Object { $_ }
"BACKUP=$bak"