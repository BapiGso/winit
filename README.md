# winit

个人系统初始化与重装仓库，当前保留两套环境：

- **Windows**：见 [`win/README.md`](win/README.md)，PowerShell / 批处理脚本统一放在 `win/`。
- **macOS**：见 [`macos/README.md`](macos/README.md)，包含 Homebrew（含本地 tap）、dotfiles、AnySearch、系统调优和 Claude 专用代理隔离；入口为 `macos/init.sh`，验证为 `macos/check.sh`。

> `winit` 是公开仓库。真实的 Xray 节点配置、GitHub token、SSH 私钥、
> Magpie 登录数据和 Claude/Codex 凭据都不要提交。仓库只保存模板和安装脚本。

## 目录结构

```text
win/
  init.ps1          # 一键初始化（Scoop 包列表直观写在脚本里）
  test.ps1          # 默认程序关联
  lock.bat          # 挂载 VHDX 并用 BitLocker 解锁
  流量计费.reg
macos/
  init.sh           # 一键初始化（Homebrew 包列表直接写在顶部）
  check.sh          # 安装后验证
  apply.sh          # 系统调优（时区/区域/浏览器）
  restore.sh        # 还原系统调优
  backup-secrets.sh # 重装前备份
  tap/Casks/        # 本地 Homebrew Cask（GiliGili / Masir / PlayCover）
  dotfiles/         # shell / git / curl 配置
  claude/           # Claude 代理隔离（自动适配当前用户）
```

## macOS 重装顺序

1. 在旧系统上先把秘密备份到加密磁盘或私有位置：

   ```sh
   ./macos/backup-secrets.sh /Volumes/你的加密盘/winit-secrets
   ```

2. 重装系统（一加平板 2 Pro 使用
   [`onepluspad-2pro-macos`](https://github.com/yzddmr6/onepluspad-2pro-macos)
   的系统镜像，`/opt/erhai` 与 ErhaiStatus / ErhaiCamera 由该镜像提供）。
3. 安装 Xcode Command Line Tools 和 Homebrew，然后克隆本仓库：

   ```sh
   git clone https://github.com/BapiGso/winit.git ~/workspace/winit
   cd ~/workspace/winit
   ```

4. 把备份中的 `xray/claude-config.json` 复制到
   `macos/claude/claude-config.json`（该文件被 git 忽略）。
5. 运行：

   ```sh
   ./macos/init.sh
   ```

6. 按 [`macos/README.md`](macos/README.md) 完成 `gh`、Claude、Masir、Magpie、
   Chrome 等账号登录，最后运行 `./macos/check.sh` 验证。

## Windows

脚本统一放在 `win/`，说明见 [`win/README.md`](win/README.md)：

| 文件 | 用途 |
|------|------|
| `win/init.ps1` | 安装 Chrome、Steam、Scoop 包、WSL、电源/主题设置等 |
| `win/test.ps1` | 设置默认浏览器、邮件、媒体和图片关联 |
| `win/lock.bat` | 挂载同目录 VHDX 并用 BitLocker 解锁 |
| `win/流量计费.reg` | 将网络接口设置为按流量计费 |
