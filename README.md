# huawei-pc-manager-simplify

华为电脑管家化简项目。

目标是把官方版管家削到只剩有用的几个入口，去掉诊断上报、资讯卡片、账号体系、自动更新这些用不上的东西。

## 改造目标

左侧菜单：**我的设备 / 华为分享 / 移动应用引擎 / 电脑优化**，36 高等距，中间不留空洞，点哪都能响应。

顺带处理掉：

- `C:\Program Files\Huawei\Hiview` 诊断组件（约 75MB）
- 智慧助手·今天的资讯 / 热搜 / 天气卡片
- 自动更新（插件开关 + `MBAUpdaterCheck.dll`）
- 首页、AI 空间、应用市场、快捷服务、玩机技巧
- 头像区、"安装个人中心"、"登录华为帐号"提示
- "我的设备"页顶部的登录引导文字

## 用法

全部脚本在 `huawei-pcmanager-lite\scripts\`，按顺序手工跑，或让 Agent 按 `AGENTS.md` 执行。

```powershell
# 1. 停进程（提权）
Start-Process powershell.exe -Verb RunAs -PassThru -Wait `
  -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','.\huawei-pcmanager-lite\scripts\stop_pcmanager.ps1'

# 2. 改文件（提权，一次改完，自动备份）
Start-Process powershell.exe -Verb RunAs -PassThru -Wait `
  -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','.\huawei-pcmanager-lite\scripts\apply_lite.ps1'

# 3. 起服务 + 截图自检
powershell -NoProfile -ExecutionPolicy Bypass -File .\huawei-pcmanager-lite\scripts\start_pcmanager.ps1
```

改动的文件、每处的精确匹配串、踩过的坑，都在 `huawei-pcmanager-lite\SKILL.md`。

## 改了什么

| 文件 | 改动 |
|---|---|
| `res\layout\mainpage.xml` | 隐藏账号区、AI 空间、应用市场、分组标题；移动应用引擎搬出 `MenuMyService`；隐藏 `MenuMyService` |
| `config\plugincfg.xml` | 7 个插件 `<open>1</open>` → `0` |
| `config\product_adapter\ProductFeature.xml` | 清空 `aizone` / `aizoneOTA` / `aizoneOTAWnd` 的机型支持 |
| `components\accessories_center\...\AccessoriesCenterMainPage.xml` | 登录提示容器 `height="0" visible="false"` |
| `config\CheckFileIntergrity.xml` | 删掉 4 个改名 DLL 的自检条目 |
| `DllCardNews / HotTopic / Weather / MBAUpdaterCheck .dll` | 改名 `.bak` |

## 回退

把 `C:\ProgramData\DoubaoBackup\PCManager_lite_<时间戳>\` 下的 `.bak` 拷回原位，DLL 改回原名，重启管家。删除的 Hiview 只能靠重装恢复。

## 适用范围

不挑机型和系统版本，装了华为电脑管家、能拿到 `C:\Program Files\Huawei\PCManager` 就行。需要管理员权限才能改 Program Files。

唯一要对的是管家自身版本：本文的匹配串按 **14.0.7.310** 写，其他版本可能属性顺序、空格数不同，动手前先核对 `SKILL.md` 里的原串还能不能搜到。

## 已知问题

重装后「华为分享」「电脑优化」入口可能不出现——这两个是运行时能力检测才显示的，改 XML 无效。事件日志里常见 `PcOptimizationCenter.exe` 崩在 `PopUpBlockingMgr.dll`（0xc0000005），属于组件自身问题。详见 `SKILL.md` 的「已知异常」。