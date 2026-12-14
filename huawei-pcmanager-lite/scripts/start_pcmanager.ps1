# ============================================================================
# huawei-pcmanager-lite / 步骤4：恢复服务并启动管家
# 用法（普通权限即可）：powershell -NoProfile -ExecutionPolicy Bypass -File <本文件>
# 执行完即结束，不做截图。
# ============================================================================
$ErrorActionPreference = 'Continue'

# 1) 服务兜底：确认基础服务在跑（apply_lite.ps1 删 Hiview 时会临时停过它）
$svc = Get-Service MBAMainService -ErrorAction SilentlyContinue
if ($svc -and $svc.Status -ne 'Running') { Start-Service MBAMainService; Start-Sleep 2 }
Get-Service MBAMainService -ErrorAction SilentlyContinue | Select-Object Name, Status | Format-Table -AutoSize

# 2) 启动管家
Start-Process 'C:\Program Files\Huawei\PCManager\PCManager.exe'

# 3) 轮询确认进程已起来（首启可能较慢，最多等 ~20 秒），只报状态不截图
$ok = $false
for ($i = 0; $i -lt 10; $i++) {
    Start-Sleep -Seconds 2
    if (Get-Process PCManager -ErrorAction SilentlyContinue) { $ok = $true; break }
}
if ($ok) { 'OK：PCManager 已启动' }
else { '警告：PCManager 未能启动，检查事件查看器 Application 日志' }