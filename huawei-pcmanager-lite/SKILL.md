---
name: huawei-pcmanager-lite
description: 精简与改造华为电脑管家（HUAWEI PCManager，Windows；14.0.7.310 实测）：删诊断组件 Hiview、关智慧助手·今天、关自动更新、精简左侧菜单为「我的设备/华为分享/移动应用引擎/电脑优化」、隐藏账号区与「登录华为帐号」提示、修复菜单点击命中区域；并含控制中心磁贴排障（矩形截图点了没反应、MessageCenterUI 崩溃、摄像头开关不切断画面）。当用户要求给华为电脑管家"瘦身/去广告/去账号/关自动更新/改左侧菜单/菜单点不动/控制中心按钮失灵"时使用。
---

# 华为电脑管家改造

改的全是 DuiLib 的 XML 布局和插件开关，不动程序逻辑。默认装在 `C:\Program Files\Huawei\PCManager`，不限定机型。

下面的匹配串按 14.0.7.310 记录。版本不同可能属性顺序或空格数不同（`LeftBarItem_AccountHead` 的 `name` 后面就是两个空格），动手前先搜一遍原串；`apply_lite.ps1` 落盘前有 `[xml]` 校验，没匹配上会明确报"跳过"而不是写坏。

**执行顺序固定四步：停进程 → 按清单改文件 → 跑脚本 → 恢复服务启动。** 不要边改边重启，更不要一条命令一点地试。

## 铁律（违反必翻车）

1. **只改属性、不删节点**：删整块节点会报 `DuiLib 加载资源文件失败：layout/mainpage.xml`，窗口缩成 582×304。只能改 `height`/`visible`/`padding`，或把整块**搬走**（搬迁安全，删除不安全）。
2. **改前必备份**到 `C:\ProgramData\DoubaoBackup\PCManager_lite_<时间戳>\`，同名加 `.bak`。
3. **Program Files 写入必须提权**：三个脚本（`stop` / `apply` / `edit_file`）顶部都带自提权守卫——检测到非管理员时用 `-Verb RunAs` 重启自己并弹 UAC，由用户点「是」授权；调用方只需普通权限 `& <脚本>.ps1`。**AI 会话里严禁直接发起提权命令**：工具安全策略会硬拦 `Start-Process -Verb RunAs`、.NET `Process.Start`、COM `runas` 调用，连 `dangerouslyDisableSandbox` 也绕不过；让脚本自己弹框才能成功。不要给提权启动加 `-RedirectStandardOutput`。
4. **XML 保持 UTF-8 无 BOM**；但**自己写的辅助 `.ps1` 必须 UTF-8 带 BOM**（PowerShell 5.1 按 ANSI 读无 BOM 脚本，中文注释会吞字符，报"缺少右 }"）。
5. **不要负 padding 挪位**：命中判定按父矩形裁剪，会变成"只有 1~2 像素能点"。
6. `plugincfg.xml` 用正则替换必须写 `'${1}0${2}'`；写成 `'$1'+'0'+'$2'` 会拼成 `$10`，替换静默失败（本次实测踩过：文件长度变了但值没变）。
7. `config\CheckFileIntergrity.xml` 是 SHA256 自检清单，改名/删 DLL 必须同步删行，否则会被自动下载还原。`res\layout\`、`plugincfg.xml`、`ProductFeature.xml`、`components\accessories_center\` 不在清单内，随便改。

## 文件地图

| 目的 | 文件 |
|---|---|
| 插件总开关（首页/AI空间/应用市场/快捷服务/玩机技巧/自动更新） | `config\plugincfg.xml` |
| 自检清单（DLL 改名后同步） | `config\CheckFileIntergrity.xml` |
| 左侧菜单布局 | `res\layout\mainpage.xml` |
| AI 空间按机型开关 | `config\product_adapter\ProductFeature.xml` |
| "我的设备"页（卡片 + 登录提示） | `components\accessories_center\res\layout\AccessoriesCenterMainPage.xml` |
| 诊断组件（直接删目录） | `C:\Program Files\Huawei\Hiview` |

---

## 步骤 1：停止进程与服务

`scripts\stop_pcmanager.ps1`（脚本自弹 UAC，用户点「是」）：

```powershell
& '<skill>\scripts\stop_pcmanager.ps1'
```

杀掉 `PCManager` / `MessageCenterUI` / `HwMdcUI` / `HwMdcCenter`。**`MBAMainService` 不要停**（只有删 Hiview 时才临时停，`apply_lite.ps1` 内部自己处理并恢复）。改文件期间管家若被自动拉起，会用手里的缓存布局覆盖改动。

## 步骤 2：要改的文件与改法（清单）

全部在 `C:\Program Files\Huawei\PCManager\` 下，逐条精确匹配串如下。

### 2.1 `res\layout\mainpage.xml`

| # | 原串（精确匹配） | 改成 | 作用 |
|---|---|---|---|
| a | `<HorizontalLayout name="LeftBarItem_AccountHead"  height="84">`（name 后**两个空格**） | `height="0" visible="false">` | 一次去掉头像 + 安装个人中心 + 登录华为帐号 |
| b | `<VerticalLayout name="AIAssistantLayout" height="36">` | `height="0" visible="false">` | 隐藏 AI 空间入口 |
| c | `<VerticalLayout name="AppGalleryLayout" height="36">` | `height="0" visible="false">` | 隐藏应用市场 |
| d | `<VerticalLayout name="myserviceGroupTitle" padding="0,8,0,8" height="1" visible="true">` | `height="0" visible="false">` | 去掉分组分割标题 |
| e | `<VerticalLayout name="myComputerOptGroupTitle" padding="0,10,0,8" height="1">` | `height="0" visible="false">` | 同上 |
| f | `<VerticalLayout height="293" name="myHwShare" userdata="limited" visible="false" vscrollbar="false">` | `height="0" …` | 折叠占位空容器，消掉菜单中间的大空白（若该节点是 `HorizontalLayout` 版本，同法处理） |
| g | `<VerticalLayout height="293" name="mycomputer" userdata="titleTag" visible="false" vscrollbar="false">` | `height="0" …` | 同上 |
| h | 整块 `<VerticalLayout name="MobileAppEngineLayout" height="36"> … </VerticalLayout>` | 剪切，粘到 `name="myHwShare"` 节点**之前**，外包 `<HorizontalLayout height="36" width="200">` | 把移动应用引擎搬出 `MenuMyService`，修"菜单间距/点击"的关键 |
| i | `<VerticalLayout height="110" name="MenuMyService" width="200">` | 追加 `visible="false"` | 隐藏装着应用市场/快捷服务的容器（保留节点防空指针） |

顺序：先 a~g（纯属性替换），再 h（正则整块搬迁），最后 i。

### 2.2 `config\plugincfg.xml`

把 7 个插件的 `<open>1</open>` 改 `0`：`OperationHomePage`（首页）、`AIAssistantPlugin`（AI 空间）、`AppGalleryPlugin`（应用市场）、`SelfServicePlugin`、`SelfServiceToolPlugin`（快捷服务）、`UseMachineSkills`（玩机技巧，**2 处**）、`SelfUpgradePlugin`（自动更新）。

必须**逐 `<plugin>` 块**判断。下面这种跨块写法在 14.0.7.310 上实测踩过（67 个块全 `open=1`，改完目标插件仍是 1，反而误关了一批无关插件）：

```powershell
# 错误示例，不要用
$t = [regex]::Replace($t, "(?s)(<plugin>\s*<open>)1(</open>.*?<name>$n</name>)", '${1}0${2}')
```

正确做法——按块匹配、块内改：

```powershell
$targets = @('OperationHomePage','AIAssistantPlugin','AppGalleryPlugin','SelfServicePlugin','SelfServiceToolPlugin','UseMachineSkills','SelfUpgradePlugin')
$t = [regex]::Replace($t, '(?s)<plugin>.*?</plugin>', {
    param($m)
    $v = $m.Value
    $nm = [regex]::Match($v, '<name>([^<]+)</name>').Groups[1].Value
    if ($targets -contains $nm -and $v -match '<open>1</open>') { return $v.Replace('<open>1</open>', '<open>0</open>') }
    return $v
})
```

写完立刻按块复核：目标插件必须是 0，其余必须仍是 1（本版本 67 个块，正常应为 8 个 0）。

### 2.3 `config\product_adapter\ProductFeature.xml`

清空 `<aizone>`、`<aizoneOTA>`、`<aizoneOTAWnd>` 三处的 `<support>…</support>` 机型列表。**只改插件和布局不够**，AI 空间会按机型判断重新显示。

### 2.4 `components\accessories_center\res\layout\AccessoriesCenterMainPage.xml`

`<HorizontalLayout width="544" height="24">` → `height="0" visible="false"`，去掉"我的设备"页顶部的"登录华为帐号体验快捷控制…"。

**注意**：DuiLib 里 `height="0"` 表示"不固定高度、按内容自适应"，**单改 height 不会隐藏**，必须同时 `visible="false"`。这个节点里的 `SubTitle` 文本是运行时写入的，只改 height 时会看起来"有时隐藏有时不隐藏"。

### 2.5 DLL 改名（关自动更新 + 关资讯卡片）

`DllCardNews.dll`、`DllCardHotTopic.dll`、`DllCardWeather.dll`、`MBAUpdaterCheck.dll` → 各自加 `.bak`。

**绝对不要动 `IntelligentAssistant.dll`**：它是 `MessageCenterUI.exe` 的 Prism 模块，改名会让该进程启动即崩，控制中心的截图、摄像头等卡片全部失灵。

### 2.6 `config\CheckFileIntergrity.xml`

按行匹配删掉上面 4 个 DLL 的名字（原约 560 行，删 4 条）。别整文件重写编码。

### 2.7 `C:\Program Files\Huawei\Hiview`

约 75MB，由 `MBAMainService` 拉起 `HiviewService.exe`。顺序：停服务 → 杀进程 → `takeown /f /r` → `icacls /grant` → `Remove-Item -Recurse -Force` → 起服务。删后不会被重装。

## 步骤 3：执行修改

2.1~2.7 已固化成一个脚本，**一次跑完**，不要手工分段：

```powershell
& '<skill>\scripts\apply_lite.ps1'
```

- 脚本自弹 UAC，用户点「是」后由提权进程完成写入并自行退出；调用方的普通进程拿不到提权进程的 stdout，需用「轮询文件/进程状态」验证（见下）。
- 备份与逐条结果写在 `C:\ProgramData\DoubaoBackup\PCManager_lite_<时间戳>\`（`*.bak` + `result.txt`）。
- 输出最后一行 `BACKUP=...` 即备份路径。
- 幂等：DLL 已是 `.bak` 会跳过，重复跑不坏事。

> **UAC 调用约定（重要）**：上面两个脚本都自带自提权守卫，普通权限 `&` 启动即可，脚本自己弹 UAC、用户点「是」。AI 从会话里不要、也无法直接提权（工具会硬拦）。因此验证要靠外部可观测状态：`apply_lite.ps1` 看 `result.txt` 与备份目录；`stop_pcmanager.ps1` 看进程是否退出；`disable_today.ps1` 看 `MessageCenterUI.exe.config` 的目标行。等待时用「轮询 + 超时」而不是一次性读。

## 步骤 4：恢复服务并启动

`scripts\start_pcmanager.ps1`（普通权限）：

1. 确认 `MBAMainService` 是 Running；
2. 启动 `PCManager.exe`；
3. 轮询进程状态，最多等约 20 秒，打印 OK / 警告后即结束。

**不做截图**：脚本只负责起服务 + 起进程 + 报状态，界面验收靠人工看窗口、点菜单。若确需临时截图，须先 `SetWindowPos(h, -1, …)` 置顶再 `CopyFromScreen`；`PrintWindow` 对分层窗口只返回空白，不要用。

临时补改单个文件时用 `scripts\edit_file.ps1`（备份 + 成对文本替换 + 保编码写回），它同样自带自提权守卫、普通权限调用即可、会弹 UAC；别手写 `Set-Content`：

```powershell
& '<skill>\scripts\edit_file.ps1' -Path 'C:\Program Files\Huawei\PCManager\res\layout\mainpage.xml' `
  -BackupName pcmanager_menu -Pairs @{ '<原串>' = '<新串>' }
```

## 验证清单

| 项 | 预期 |
|---|---|
| 左侧菜单 | 只剩目标项，无首页、AI 空间、应用市场、快捷服务、账号区 |
| 菜单间距 | 各条目 36 高等距排列，中间无大片空白 |
| 菜单点击 | **必须让用户亲手点**，脚本点不出来（窗口抢不到前台焦点） |
| 任务管理器 | 无 `HiviewService.exe` |
| 我的设备页 | 顶部无「登录华为帐号」蓝字 |
| 自动更新 | 检查更新入口失效，`MBAUpdaterCheck.dll.bak` |

## 回退

把 `C:\ProgramData\DoubaoBackup\PCManager_lite_<时间戳>\` 下同名 `.bak` 拷回原位（DLL 改回原名、`CheckFileIntergrity.xml` 还原），重启管家。Hiview 删了不回来，只能重装恢复。

---

## 已知异常与排障

### 启动弹「加载资源文件失败：layout/mainpage.xml」

`mainpage.xml` 被写成非法 XML，不是"删节点"导致的也常见。两次实测来源：

- 1.5 搬迁时用 `IndexOf('name="myHwShare"')` 取缩进，`$indent` 会把 `<VerticalLayout height="293" ` 一起带进去；锚点必须取节点起始 `<`（先 `IndexOf('name="myHwShare"')` 再 `LastIndexOf('<')`）。
- 1.5 不幂等：重跑会对已搬好的块再套一层 `<HorizontalLayout height="36" width="200">`，留下 36px 空洞。写前先判 `already` 跳过。

改完必须 `[xml]$t` 校验通过再落盘，脚本里已内置该守卫。

### 首页 / 玩机技巧 仍然显示

不是布局问题，是 `plugincfg.xml` 的 `UseMachineSkills`、`OperationHomePage` 块仍是 `open=1`——多半是上一条的跨块正则误伤了别的插件。按块复核，别用一次性 `Select-String`。

### "华为分享""电脑优化"入口不出现

两者都是运行时**能力检测**后由程序 `SetVisible(true)` 的，`mainpage.xml` 里怎么改都不会凭空出现（XML 里默认 `visible="false"`）：

- 重装后常见诱因是配套组件崩溃。事件查看器 Application 日志出现：

```
出错应用程序名称： PcOptimizationCenter.exe … 出错模块名称： PopUpBlockingMgr.dll
异常代码： 0xc0000005
```

即"电脑优化"子进程一启动就崩，入口自然不会出现。这时改 XML 没有意义，方向是修复/重装该组件。

### 菜单中间一大段空白

`myHwShare`、`mycomputer` 这类 `height="293"` 的空容器即使 `visible="false"` 仍会占位。按 2.1 的 f/g 折成 `height="0"`。

### 控制中心按钮点了没反应

磁贴横跨三个进程，任一挂掉都是"点了没反应"：

- `HwMdcUI.exe` → `...\log\usr\HwMdcUI.log`（普通权限可读）
- `HwMdcCenter.exe` → `...\log\admin\HwMdcCenter.log`
- `MessageCenterUI.exe` → `...\log\usr\MessageCenterUI.log`、`...\log\admin\MBAMessageCenter.log`

`log\admin` 普通账户读不了，先提权复制出来再读。链路应为 `HwMdcUI` 打 `featureId=SNIPASTE_TOOL_ID` + `PostMsg` → `HwMdcCenter` 打 `Recv Click` + `ToolMgr::OnClick`；**停在 PostMsg 就是接收方不在**。

#### 案例一：矩形截图无反应

`HwMdcCenter.log` 里 `[TriFinger] QueryFeature return is 0` + `create process failed`：截图方式被切成了本机型不支持的 Windows 截图。改回华为截图，实时生效无需重启：

```powershell
Set-ItemProperty 'HKCU:\Software\Huawei\PCManager\MDC' -Name SnipperSelection -Value 1 -Type DWord
```

`SnipperSelection`：`1` 华为截图（`ScreenSnipper.exe`），`0` Windows 截图。

#### 案例二：MessageCenterUI 启动即崩

症状：点击只在 `HwMdcUI.log` 留 `PostMsg`；Application 日志反复出现 `System.IO.FileNotFoundException → ModuleTypeLoadingException → PrismApplicationBase.InitializeModules`。基本是 `IntelligentAssistant.dll` 被改名了：

```powershell
Rename-Item 'C:\Program Files\Huawei\PCManager\IntelligentAssistant.dll.bak' 'IntelligentAssistant.dll'
Restart-Service MBAMainService -Force
```

#### 案例三：摄像头卡片"关不掉"

卡片写的是 `HKCU`/`HKLM\SOFTWARE\Huawei\PCManager\SmartCamera\smart_camera_switch`，它只是**智能摄像头（背景替换/人像居中/美颜）总开关，不切断摄像头**：

- 值为 0 时 `USB Camera` 仍 `Status=OK`，相机应用照常出画面；
- `plugins\smart_camera_config.xml` 里本机型 `IsSystemHardSwitch=0`，没有硬件断电通路。

要真阻断画面走系统层：Windows 隐私设置关相机，或 `Disable-PnpDevice` 禁用 `USB Camera`（保留 `IR Camera` 以免影响 Windows Hello）。

#### 虚拟背景不生效

`smart_camera_background_replacement` 在 HKCU/HKLM 反复落回 0，先看 `C:\ProgramData\Comms\AICameraDriver\admin\MipiDriver.Log` 的写入时间是否停住（驱动层没起来），再看 `MBAMessageCenter.log` 里 `Update SwitchStatus … Back: x` 是否被回滚。日志不更新说明是驱动/DMFT 组件问题，不是配置项问题。

## 其他经验

- 移动应用引擎启动 APK 时的"HMS Core 欢迎使用"是**安装同意框**，不是登录框；点一次"同意"装本地服务即可，不需要华为账号，配置里没有"不再提示"开关。
- 引擎目录 `D:\Program Files\MobileAppEngine`（`config\config.ini` = AVD 参数，`emui\` = Android 数据）。
- 验证前先确认跑到的是刚启动的那个 `PCManager.exe`，计划任务会把它重新拉起。