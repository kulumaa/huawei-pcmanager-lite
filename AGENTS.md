# AGENTS.md

本文件是给 AI Agent 的工作约定。人看 `README.md`。

## 项目定位

把华为电脑管家（HUAWEI PCManager）改造成极简形态：去掉诊断、资讯、账号、AI 空间、应用市场、快捷服务、自动更新，左侧菜单只留「我的设备 / 华为分享 / 移动应用引擎 / 电脑优化」。

改造手段**只有两种**：改 DuiLib 布局 XML 的属性、改插件开关。不改程序逻辑、不逆向、不注入。

## 目录

```
huawei-pcmanager-lite/
├── SKILL.md                  # 完整配方：文件清单、精确匹配串、排障
└── scripts/
    ├── stop_pcmanager.ps1    # 1 停进程
    ├── apply_lite.ps1        # 3 一次改完（备份 + 全部替换 + 日志）
    ├── start_pcmanager.ps1   # 4 起服务 + 起进程（不截图）
    └── edit_file.ps1         # 临时补改单个文件
```

## 执行规约

1. **顺序固定**：停进程 → 改文件 → 启动 → 验证。禁止边改边重启，禁止一条命令改一处地试。
2. **先读 `SKILL.md`**，按里面的精确匹配串操作。不要凭记忆构造替换串——这个版本换过大小写、空格数（`LeftBarItem_AccountHead` 的 `name` 后面是两个空格）。
3. **Program Files 写入必须提权**：三个脚本（`stop` / `apply` / `edit_file`）顶部自带自提权守卫——非管理员时用 `-Verb RunAs` 重启自己弹 UAC，由用户点「是」；调用方用**普通权限** `& <脚本>.ps1` 启动即可。AI 不要、也无法直接从会话发起提权命令（工具安全策略硬拦 `Start-Process -Verb RunAs`、.NET `Process.Start`、COM `runas`，`dangerouslyDisableSandbox` 也绕不过）；验证靠轮询外部状态（文件/进程/result.txt），不靠提权进程的 stdout。
4. **每次改前备份**到 `C:\ProgramData\DoubaoBackup\PCManager_lite_<时间戳>\`，`.bak` 同名同扩展。
5. **辅助 `.ps1` 存 UTF-8 带 BOM**，否则 Windows PowerShell 5.1 按 ANSI 读中文注释会报"缺少右 }"。
6. **`plugincfg.xml` 必须逐 `<plugin>` 块替换**，禁止跨块正则（`(?s)<plugin><open>1</open>.*?<name>X` 会命中别的插件的 `<open>`，导致目标没关、无关插件被关）；写完按块复核：目标是 0、其余仍是 1。`mainpage.xml` 改完必须 `[xml]` 校验通过再落盘。
7. **只改属性不删节点**；要挪位置就整块搬迁，不要负 padding。
8. `start_pcmanager.ps1` 不做截图，启动后轮询进程状态即结束；界面验收靠人工看窗口/点菜单。若确需临时截图，仍须先 `SetWindowPos` 置顶再 `CopyFromScreen`，`PrintWindow` 对分层窗口返回空白。
9. **菜单能不能点必须让用户亲手验**，脚本点不出来（抢不到前台焦点）。

## 边界

- 不碰 `IntelligentAssistant.dll`：它是 `MessageCenterUI.exe` 的 Prism 模块，改名会让控制中心截图、摄像头全部失灵。
- 不承诺"华为分享""电脑优化"入口必然出现：那是运行时能力检测决定的，条件不满足改 XML 无效。
- 删除类操作（Hiview、DLL 改名）先备份、先告知；用户拒绝的方案不要换写法重试。

## 交付

- 改完给出：备份路径、逐条改动结果；界面由用户人工验收（菜单点击必须亲手点）。脚本不产出截图。
- 用户的验收标准是"点得动、没空洞、功能还在"。任何一项不满足都算没做完，不要用"配置已改"代替验收。