# macOS 重装与恢复

本目录把本机安装的 Homebrew 包（含本地 tap）、dotfiles、AnySearch 和 Claude
代理隔离整理成可复现脚本，全部自动适配当前登录用户（不再写死用户名）。

## 目录结构

```text
macos/
  init.sh                  # 一键安装（Homebrew 包列表写在顶部 + dotfiles + AnySearch + 系统调优 + Claude）
  check.sh                 # 重装后验证
  apply.sh                 # 时区、区域、浏览器语言和隐私开关
  restore.sh               # 还原系统调优
  backup-secrets.sh        # 重装前导出本地秘密
  tap/Casks/               # 本地 Homebrew tap（giligili / masir / playcover）
  dotfiles/                # zsh / curl / git 配置
  claude/                  # Xray / PF / hosts / 启动器
```

## 适用环境

- Apple Silicon / ARM64 macOS；一加平板 2 Pro 的原生 macOS 镜像（来自
  [`onepluspad-2pro-macos`](https://github.com/yzddmr6/onepluspad-2pro-macos)）
  自带 `/opt/erhai`、ErhaiCamera、ErhaiStatus，不需要通过本仓库安装。
- 系统用户：自动识别当前用户（`$(id -un)` / `$HOME`）。
- 可选系统调优（`apply.sh`）：时区 `Europe/Amsterdam`，区域 `nl_NL`，首选语言
  `zh-Hant-TW` / `zh`。
- 不配置 Homebrew 自动更新。

## 应用列表（均由 Homebrew 管理）

所有包集中在 [`init.sh`](init.sh) 顶部的 `BREW_FORMULAE` 与 `BREW_CASKS` 数组中，
安装时自动跳过已安装的包：

- **Formulae**：`displayplacer`、`gh`、`go`、`python@3.15`、`xray`
- **官方 Casks**：`claude-code`、`codex`、`google-chrome`、`iina`、`magpie`、`winc`
- **本地 Tap Casks（`macos/tap/Casks/` → `local/winit`）**：
  - `giligili`（`0.1.24`）
  - `masir`（`0.1.14`，同时链接 `masir` CLI）
  - `playcover`（`4.0.0-prerelease`）
- **Codex Skill**：`AnySearch`（`4.0.0`，安装到 `~/.codex/skills/anysearch`）

## 重装前：备份秘密

`winit` 是公开仓库，不能保存真实节点配置和登录 token。重装前先导出到加密盘
或私有目录：

```sh
./macos/backup-secrets.sh /Volumes/你的加密盘/winit-secrets
```

## 重装后：自动安装

1. 安装 Xcode Command Line Tools 和 Homebrew：

   ```sh
   xcode-select --install
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   eval "$(/opt/homebrew/bin/brew shellenv)"
   ```

2. 克隆仓库并恢复真实 Xray 配置：

   ```sh
   git clone https://github.com/BapiGso/winit.git ~/workspace/winit
   cd ~/workspace/winit
   cp /Volumes/你的加密盘/winit-secrets/xray/claude-config.json \
     macos/claude/claude-config.json
   ```

   如果还没有真实配置，可先从模板复制并填入节点信息：

   ```sh
   cp macos/claude/claude-config.example.json \
     macos/claude/claude-config.json
   ```

3. 一键执行：

   ```sh
   ./macos/init.sh
   ```

   可用开关：

   ```sh
   ./macos/init.sh --skip-brew
   ./macos/init.sh --skip-dotfiles
   ./macos/init.sh --skip-skills
   ./macos/init.sh --skip-system
   ./macos/init.sh --skip-claude
   ./macos/init.sh --force          # 覆盖已有系统调优快照
   ```

   如需通过代理下载：

   ```sh
   http_proxy=http://192.168.3.119:10808 https_proxy=http://192.168.3.119:10808 ./macos/init.sh
   ```

## 重装后：手工步骤

1. 登录 GitHub CLI 并配置 Git：

   ```sh
   gh auth login
   gh auth setup-git
   ```

2. 打开 Masir，导入订阅/节点并允许安装 privileged helper。
3. 打开 Magpie 并重新连接 Codex。
4. 打开 Chrome 登录同步。
5. 运行 `claude` 完成登录（以当前用户身份运行，有效 GID 切换为 `claude_proxy` 600，PF 只放行 `127.0.0.1:7981`）。

## 验证

```sh
./macos/check.sh
```
