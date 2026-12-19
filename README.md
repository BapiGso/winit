# winit

个人系统初始化与重装仓库。当前保留两套环境：

- **Windows**：仓库根目录原有的 PowerShell / 批处理脚本。
- **macOS**：见 [`macos/README.md`](macos/README.md)，包含 Homebrew、dotfiles、
  手工应用、AnySearch 和 Claude 专用代理隔离。
- **`fuck-claude/`**：环境指纹调优脚本（时区、区域、浏览器语言与隐私信号），
  以及本机 Claude 的 Xray/PF/hosts/启动器配置。详见
  [`fuck-claude/README.md`](fuck-claude/README.md)。

> `winit` 是公开仓库。真实的 Xray 节点配置、GitHub token、SSH 私钥、
> Magpie 登录数据和 Claude/Codex 凭据都不要提交。仓库只保存模板和安装脚本。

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
   `fuck-claude/claude/claude-config.json`（该文件被 git 忽略）。
5. 运行：

   ```sh
   ./macos/bootstrap.sh
   ```

6. 按 [`macos/README.md`](macos/README.md) 完成 `gh`、Claude、Masir、Magpie、
   Chrome 等账号登录和验证。

## Windows（原有文件）

以下脚本保留在根目录，避免破坏原有路径：

| 文件 | 用途 |
|------|------|
| `init.ps1` | 安装 Chrome、Steam、Scoop 包、WSL、电源/主题设置等 |
| `test.ps1` | 设置默认浏览器、邮件、媒体和图片关联 |
| `lock.bat` | 挂载同目录 VHDX 并用 BitLocker 解锁 |
| `SFTA/` | 按用户修改 Windows 文件关联的脚本 |
| `流量计费.reg` | 将网络接口设置为按流量计费 |
