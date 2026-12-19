# fuck-claude

把本机环境调成更容易在 [fuck-claude.app](https://fuck-claude.app/) 拿到 **CLEAR** 的状态，并支持一键恢复。

本仓库已整合进 [`BapiGso/winit`](https://github.com/BapiGso/winit) 的
`fuck-claude/` 目录，同时保留独立运行能力。

支持：

| 平台 | Apply | Restore |
|------|-------|---------|
| **macOS** | `./bin/apply.sh` | `./bin/restore.sh` |
| **Linux** | `./bin/apply.sh` | `./bin/restore.sh` |
| **WSL** | `./bin/apply.sh`（自动识别） | `./bin/restore.sh` |
| **Windows** | `.\bin\apply.ps1` | `.\bin\restore.ps1` |

> 社区探测页调优脚本，**非** Claude / Anthropic 官方工具。
> 与 Claude Code **一一对应**的主要是 **系统时区**；其它是相关指纹。

## 背景

| 信号 | 权重（约） | 脚本是否处理 |
|------|------------|--------------|
| 系统时区（Claude 同款） | 26 | 改为非中国区（默认阿姆斯特丹 / `Europe/Amsterdam`） |
| 浏览器语言 | 20 | 默认 `zh-TW` / `zh`（台湾繁体） |
| 中文字体 | 17 | **不处理**（删系统字体风险高） |
| Intl 区域 | 8 | 默认 `nl_NL` / `nl-NL` |
| 时区偏移 | 6 | 随系统时区 |
| DNT / GPC | 3 | 尽量开启 |

常见「够用」结果（Brave + 正确时区）：

- **Verdict: CLEAR**
- 字体项在中文系统上仍可能 **+17**（可忽略）

## 仓库结构

```text
bin/
  apply.sh / restore.sh     # 路由：macOS / Linux / WSL
  apply-macos.sh / restore-macos.sh
  apply-linux.sh / restore-linux.sh
  apply-wsl.sh / restore-wsl.sh   # WSL 双边（Linux 访客 + Windows 宿主）
  apply.ps1 / restore.ps1         # 原生 Windows
lib/
  common.sh                 # bash 公共（含 WSL 检测）
  browsers.py               # Chromium Preferences（WSL 可同时打 Windows 配置）
claude/
  claude-config.example.json # Xray 节点配置脱敏模板
  files/                    # Xray/PF/hosts/启动器/Chrome 登录桥配置
  src/                      # claude-run-erhai 权限切换辅助程序
  README.md
```

## Claude 专用代理

本机 Claude 专用的 Xray、PF、hosts 和启动配置由 `claude/` 管理。Claude
以 `erhai` 身份运行并使用 `claude_proxy` 组，PF 只允许该组访问
`127.0.0.1:7981`，其余权限保持为 `erhai` 的完整权限。
直接运行 `claude` 会经 `/opt/homebrew/bin/claude -> /usr/local/bin/claude-isolated`
启动（启动时需要管理员授权以设置受限进程组，sudo 缓存期内可免输）。
使用 `bin/claude-capture-macos.sh` 抓取、`bin/claude-apply-macos.sh` 恢复。
详见 [claude/README.md](claude/README.md)。

真实节点配置不入库：复制 `claude/claude-config.example.json` 为
`claude/claude-config.json` 并填写节点信息；后者已由 `.gitignore` 排除。

状态目录（所有平台）：

```text
~/.fuck-claude/   (Windows: %USERPROFILE%\.fuck-claude\)
  state.json
  backups/<timestamp>/
  last-run.log
```

## 安装

```bash
git clone https://github.com/yiancode/fuck-claude.git
cd fuck-claude
chmod +x bin/*.sh
```

Windows 建议安装 [Python 3](https://www.python.org/)（JSON 补丁更安全）。PowerShell 5.1+ 即可运行。

---

## macOS

```bash
./bin/apply.sh              # 或 ./bin/apply-macos.sh
./bin/apply.sh --dry-run
FUCK_CLAUDE_TIMEZONE=Europe/Paris ./bin/apply.sh
./bin/restore.sh
```

会改：

1. 时区 → `Europe/Amsterdam`（管理员密码）
2. 关闭自动时区
3. `AppleLocale` / `AppleLanguages`（`nl_NL` / `zh-Hant-TW,zh`）
4. Chrome / Edge / Brave Preferences + 部分 policy
5. `~/.curlrc` GPC/DNT 头（可选追加）

验证：

```bash
readlink /etc/localtime
date +%z
open -a "Brave Browser" "https://fuck-claude.app/"
```

---

## Linux

依赖：`python3`、`systemd`/`timedatectl`（改时区需要 sudo）。

```bash
./bin/apply.sh              # 或 ./bin/apply-linux.sh
sudo ./bin/apply-linux.sh   # 若希望少交互，也可先 sudo 再跑时区段
./bin/restore.sh
```

会改：

1. `timedatectl set-timezone Europe/Amsterdam`（sudo）
2. `localectl`（若可用）+ 用户级 `~/.config/fuck-claude/env.sh`（`LANG=nl_NL.UTF-8`，语言 `zh-TW`）
3. 补丁 `~/.config` 下 Chrome / Chromium / Edge / Brave
4. `~/.curlrc`

验证：

```bash
timedatectl
date +%z
# 新开终端后
echo "$LANG"
xdg-open https://fuck-claude.app/   # 或手动打开 Brave
```

---

## WSL（Windows Subsystem for Linux）

WSL 上要分清两层环境：

| 谁在读信号 | 在哪改 |
|------------|--------|
| **Claude Code 跑在 WSL 里** | WSL 的 `timedatectl` 时区 |
| **浏览器打开 fuck-claude.app** | **Windows 宿主** 时区 + Chrome/Edge/Brave |

`apply-wsl.sh` **两边都会改**（可关掉某一边）。

在 WSL 终端：

```bash
cd /path/to/fuck-claude
chmod +x bin/*.sh

./bin/apply.sh              # 自动走 apply-wsl.sh
# 或显式：
./bin/apply-wsl.sh
./bin/apply-wsl.sh --dry-run
./bin/apply-wsl.sh --skip-windows-tz          # 只改 WSL，不动 Windows 时区
./bin/apply-wsl.sh --skip-windows-browsers    # 不补丁 Windows 浏览器配置

./bin/restore.sh
```

会做的事：

1. **WSL**：`sudo timedatectl set-timezone Europe/Amsterdam`
2. **Windows**：`tzutil.exe /s "W. Europe Standard Time"`（可用 `--skip-windows-tz` 跳过）
3. WSL 用户 `LANG=nl_NL.UTF-8`，语言 `zh-TW`（`~/.config/fuck-claude/env.sh`）
4. 补丁 **Linux** `~/.config` 浏览器（若有）
5. 补丁 **Windows** 浏览器：`/mnt/c/Users/<你>/AppData/Local/...`（需能访问 `/mnt/c`）

环境变量：

```bash
export FUCK_CLAUDE_TIMEZONE=Europe/Amsterdam               # WSL IANA
export FUCK_CLAUDE_TIMEZONE_WIN="W. Europe Standard Time"  # Windows tzutil
export FUCK_CLAUDE_WIN_LOCALAPPDATA=/mnt/c/Users/你的用户名/AppData/Local
export FUCK_CLAUDE_BROWSER_MODE=both   # both|linux|windows
```

验证：

```bash
# WSL 侧（Claude Code）
timedatectl
date +%z

# Windows 侧时区
tzutil.exe /g

# 探测页：在 Windows 的 Brave/Chrome 里打开
# https://fuck-claude.app/
```

注意：

- 改 Windows 时区/浏览器前，请**退出 Windows 上的浏览器**
- 若 `/mnt/c` 无权限，先检查 WSL 驱动器挂载
- 仅在 WSL 里扫网页、却用 Linux 浏览器，时区仍以 WSL 为准；日常仍建议用 **Windows Brave** 扫 fuck-claude.app

---

## Windows（原生，非 WSL）

在 **PowerShell** 中（改时区建议「以管理员身份运行」）：

```powershell
cd path\to\fuck-claude
Set-ExecutionPolicy -Scope Process Bypass

.\bin\apply.ps1
.\bin\apply.ps1 -DryRun
.\bin\apply.ps1 -Timezone "Romance Standard Time"
.\bin\restore.ps1
```

默认时区：`W. Europe Standard Time`（对应 `Europe/Amsterdam`）。

可用环境变量：

```powershell
$env:FUCK_CLAUDE_TIMEZONE_WIN = "W. Europe Standard Time"
```

会改：

1. `tzutil /s ...`
2. 用户语言列表尽量 `zh-TW`
3. Chrome / Edge / Brave `Preferences`（优先 Python）
4. `%USERPROFILE%\.curlrc`

验证：

```powershell
tzutil /g
start https://fuck-claude.app/
```

---

## 通用说明

### 执行前

- **完全退出** 浏览器，避免 Preferences 被写回
- 记下当前时区（`restore` 会从快照恢复）

### 不会做的事

- 不删除中文字体
- 不改 VPN / IP
- 不保证 100% 通过（时区被改回中国区会立刻失败）

### 时区又变回中国？

- macOS：关掉「自动设置时区」
- Linux：检查是否有工具在改 `timedatectl`
- Windows：检查「自动设置时区」与定位服务

然后重新 `apply`。

### 环境变量（Unix）

| 变量 | 默认 | 含义 |
|------|------|------|
| `FUCK_CLAUDE_TIMEZONE` | `Europe/Amsterdam` | IANA 时区 |
| `FUCK_CLAUDE_TIMEZONE_WIN` | `W. Europe Standard Time` | Windows / WSL 宿主时区 |
| `FUCK_CLAUDE_LOCALE` | `nl_NL` | 区域 |
| `FUCK_CLAUDE_LANGS` | `zh-TW,zh` | 语言列表 |
| `FUCK_CLAUDE_STATE_DIR` | `~/.fuck-claude` | 状态目录 |

## 安全与免责

- 改系统时区需要管理员 / sudo
- 状态只写在用户目录
- 与 Anthropic 无关；请遵守当地法律与服务条款
- MIT License — 见 [LICENSE](./LICENSE)

## 推荐浏览器

日常用 **Brave**（Fingerprinting → Strict，语言设为 `zh-TW` / `zh`）。字体 +17 在中文系统上很常见，**CLEAR 判决下可忽略**。
