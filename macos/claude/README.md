# Claude 代理与权限配置

本目录保存本机 Claude 专用的 Xray、PF、hosts、启动器和代理环境配置，
自动适配当前登录用户（不再写死用户名）。

真实节点配置不提交到 git：复制 `claude-config.example.json` 为
`claude-config.json` 并填写节点信息，后者已由 `.gitignore` 排除。

## 运行方式

- 直接运行 `claude` 会通过 `/opt/homebrew/bin/claude -> /usr/local/bin/claude-isolated`
  启动；启动时需要管理员授权，用于设置受限进程组（sudo 缓存期内可免输）。
- Claude 以当前用户身份运行，拥有当前用户的文件、钥匙串、桌面和命令行权限。
- 启动时通过 `claude-run-user` 将真实/有效 GID 设为 `claude_proxy`（GID 600）。
- PF 只允许 `claude_proxy` 组访问 `127.0.0.1:7981`，阻止其他出站网络
  （包括本机其他端口）。
- `claude-isolated` 通过 `launchctl asuser` 进入当前控制台用户的图形登录会话，
  因此 `displayplacer`、System Events 和窗口操作都可用。

## 文件映射

| 仓库路径 | 系统路径 | 权限 |
|---------|---------|------|
| `macos/claude/claude-config.json`（本地，不入库；模板 `claude-config.example.json`） | `/usr/local/etc/xray/claude-config.json` | `root:wheel 600` |
| `macos/claude/files/Library/LaunchDaemons/com.claude.xray.plist` | `/Library/LaunchDaemons/com.claude.xray.plist` | `root:wheel 644` |
| `macos/claude/files/Library/LaunchDaemons/com.claude.pf.plist` | `/Library/LaunchDaemons/com.claude.pf.plist` | `root:wheel 644` |
| `macos/claude/files/etc/pf.anchors/claude` | `/etc/pf.anchors/claude` | `root:wheel 644` |
| `macos/claude/files/etc/hosts.claude-block` | `/etc/hosts` 中的 `claude-block` 段 | `root:wheel 644` |
| `macos/claude/files/usr/local/bin/claude-isolated` | `/usr/local/bin/claude-isolated` | `root:wheel 755` |
| `macos/claude/src/claude-run-user.c` | 编译为 `/usr/local/bin/claude-run-user` | `root:wheel 755` |
| `macos/claude/files/claude-settings.json` | `~/.claude/settings.json` | `<user>:staff 600` |

## 使用

首次配置先准备本地真实节点配置：

```sh
cp macos/claude/claude-config.example.json macos/claude/claude-config.json
# 编辑 macos/claude/claude-config.json，填入节点信息
```

把仓库配置应用到系统并重载服务（自动识别 `SUDO_USER` / 控制台用户，也可用 `CLAUDE_USER=xxx` 指定）：

```sh
sudo ./macos/claude/apply.sh
```

如需使用别的配置文件，可设置 `CLAUDE_CONFIG_FILE=/path/to/config.json`。

## 检查

```sh
./macos/check.sh
sudo pfctl -sr -a claude
launchctl print system/com.claude.xray
```

在 Claude Code 的 shell 中验证进程组和网络：

```sh
id -g                                          # 应为 600
curl https://api.github.com/zen                # 应通过 HTTP_PROXY 成功
curl --noproxy '*' https://api.github.com/zen  # 应失败
```
