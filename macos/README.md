# macOS 重装与恢复

本目录把本机安装的 Homebrew 包、dotfiles、手工应用、AnySearch 和 Claude
代理隔离整理成可复现脚本。

## 适用环境

- Apple Silicon macOS；一加平板 2 Pro 的原生 macOS 镜像（来自
  [`onepluspad-2pro-macos`](https://github.com/yzddmr6/onepluspad-2pro-macos)）
  自带 `/opt/erhai`、ErhaiCamera、ErhaiStatus，不需要通过本仓库安装。
- 系统用户：`erhai`。
- 目标系统设置：时区 `Europe/Amsterdam`，区域 `nl_NL`，首选语言
  `zh-Hant-TW` / `zh`。
- 不配置 Homebrew 自动更新。

## 重装前：备份秘密

`winit` 是公开仓库，不能保存真实节点配置和登录 token。重装前先导出到加密盘
或私有目录：

```sh
./macos/backup-secrets.sh /Volumes/你的加密盘/winit-secrets
```

备份内容：

- `/usr/local/etc/xray/claude-config.json`（Claude 专用节点凭据）
- `~/Library/Application Support/masir`
- `~/Library/Application Support/giligili`
- `~/.config/magpie`
- `~/.config/gh/hosts.yml`
- `~/.codex/config.toml`（Magpie 本地 bearer token）
- `~/.codex/skills/anysearch/.env`（如果配置了 API key）
- `~/.claude.json`
- `~/.ssh`

导出目录包含明文凭据，恢复完成后请删除。Claude Code Keychain 凭据和浏览器
登录态不建议整库搬运，重装后重新登录。

## 重装后：自动安装

1. 安装 Xcode Command Line Tools：

   ```sh
   xcode-select --install
   ```

2. 安装 Homebrew：

   ```sh
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   eval "$(/opt/homebrew/bin/brew shellenv)"
   ```

3. 克隆仓库并恢复真实 Xray 配置：

   ```sh
   git clone https://github.com/BapiGso/winit.git ~/workspace/winit
   cd ~/workspace/winit
   cp /Volumes/你的加密盘/winit-secrets/xray/claude-config.json \
     fuck-claude/claude/claude-config.json
   ```

   如果还没有真实配置，可先从模板复制：

   ```sh
   cp fuck-claude/claude/claude-config.example.json \
     fuck-claude/claude/claude-config.json
   ```

   然后填入 VLESS 地址、UUID、xhttp path、SNI 和 DNS bootstrap 信息。

4. 一键执行：

   ```sh
   ./macos/bootstrap.sh
   ```

   可用开关：

   ```sh
   ./macos/bootstrap.sh --skip-brew
   ./macos/bootstrap.sh --skip-dotfiles
   ./macos/bootstrap.sh --skip-apps
   ./macos/bootstrap.sh --skip-system
   ./macos/bootstrap.sh --skip-claude
   ```

脚本依次执行：

1. `brew bundle --file macos/Brewfile`
2. 安装 `~/.zprofile`、`~/.zshrc`、`~/.curlrc`、`~/.gitconfig`（旧文件备份到
   `~/.winit-backups/<timestamp>/dotfiles`）
3. 安装 GiliGili、Masir、AnySearch
4. 运行 `fuck-claude/bin/apply-macos.sh`（时区、区域、浏览器语言和隐私开关）
5. 如果 `fuck-claude/claude/claude-config.json` 存在，运行
   `sudo fuck-claude/bin/claude-apply-macos.sh` 配置 Xray、PF、hosts、启动器和
   Chrome 登录桥

## 重装后：手工步骤

1. 登录 GitHub CLI 并配置 Git：

   ```sh
   gh auth login
   gh auth setup-git
   ```

2. 打开 Masir，导入订阅或登录，允许它安装 privileged helper。
   检查：

   ```sh
   launchctl print system/com.masir.masird
   ```

3. 打开 Magpie 并重新连接 Codex。Magpie 会重新生成
   `~/.codex/config.toml` 和本地 bearer token；不要把该 token 提交到仓库。

4. 打开 Chrome，登录并同步浏览器数据；在“系统设置 → 桌面与程序坞 →
   默认网页浏览器”里选择 Google Chrome。

5. 运行：

   ```sh
   claude
   ```

   完成浏览器 OAuth 登录。Claude 以 `erhai` 身份运行，但有效 GID 切换为
   `claude_proxy`（600），PF 只允许该组访问 `127.0.0.1:7981`。

   如果 OAuth 没有走 Chrome，可以显式启用只允许 Claude OAuth URL 的 Chrome
   桥：

   ```sh
   CLAUDE_BROWSER=/usr/local/bin/claude-browser claude
   ```

6. 如果系统菜单语言没有立刻变成繁体中文，注销并重新登录。

## 验证

```sh
brew bundle check --file macos/Brewfile
readlink /etc/localtime
date +%z
defaults read -g AppleLocale
defaults read -g AppleLanguages
```

Claude 隔离（网络验证命令应在 Claude Code 的 shell 中执行）：

```sh
sudo pfctl -sr -a claude
launchctl print system/com.claude.xray
curl https://api.github.com/zen
curl --noproxy '*' https://api.github.com/zen
```

在 Claude Code 中执行 `!id -g` 应看到 `600`；直连（`--noproxy '*'`）应失败，
经 `HTTP_PROXY` 应成功。

## 说明

- `fuck-claude/bin/apply-macos.sh` 会修改系统时区、区域、语言和浏览器
  Preferences，并在 `~/.fuck-claude/` 保存快照；可用
  `./fuck-claude/bin/restore-macos.sh` 还原。
- 不需要单独创建 `claude` 用户。旧 `claude` 用户相关脚本仅作为兼容保留。
- `displayplacer` 已安装用于手动调整分辨率和旋转，本仓库不设置自动恢复显示
  配置。
- Homebrew 自动更新未配置；需要更新时手动运行 `brew update && brew upgrade`。
