# macOS 手工应用与工具

## Homebrew

由 [`../Brewfile`](../Brewfile) 安装：

| 类型 | 包 |
|------|----|
| Formula | `displayplacer`、`gh`、`go`、`python@3.13`、`xray` |
| Cask | `claude-code`、`codex`、`google-chrome`、`magpie`、`winc` |

依赖包（`ca-certificates`、`mpdecimal`、`openssl@3`、`readline`、`sqlite`、`xz`）
由 Homebrew 自动安装，不单独固定。

没有配置 Homebrew 自动更新任务。

## 整理时版本（2026-12-19）

| 包 | 版本 |
|----|------|
| `displayplacer` | 1.4.0 |
| `gh` | 2.107.0 |
| `go` | 1.27.5 |
| `python@3.13` | 3.13.18 |
| `xray` | 26.11.9 |
| `claude-code` | 2.1.345 |
| `codex` | 0.178.0 |
| `google-chrome` | 159.0.8154.108 |
| `magpie` | 0.1.6625（应用内已自动更新到 0.1.6632） |
| `winc` | 0.3.601 |
| GiliGili | 0.1.20（重装脚本固定 0.1.21） |
| Masir | 0.1.14 |
| AnySearch skill | 4.0.0 |
| ErhaiCamera / ErhaiStatus | 0.12.2（系统镜像自带） |

## 手工应用

| 应用 | 来源 | 安装方式 | 备注 |
|------|------|----------|------|
| GiliGili | `mengdehong/GiliGili` GitHub Release | `./install-giligili.sh` | 当前脚本固定 v0.1.21，arm64/x64 自动选择；ad-hoc 签名，脚本会去掉 quarantine |
| Masir Desktop | `Gozargah/Masir` GitHub Release | `./install-masir.sh` | 当前脚本固定 v0.1.14，带 checksums 校验；首次打开时允许安装 helper |
| AnySearch skill | `anysearch-ai/anysearch-skill` | `./install-anysearch.sh` | 安装到 `~/.codex/skills/anysearch`，固定 v4.0.0 并校验 `SHA256SUMS.txt` |
| ErhaiCamera / ErhaiStatus | 一加平板 2 Pro macOS 镜像 | 不在 winit 安装 | 位于 `/opt/erhai/Applications`，随系统镜像提供 |
| Claude Code URL Handler | `claude-code` cask / Claude Code | 随 Claude Code 登录生成 | 位于 `~/Applications` |

## Masir 运行时

首次打开 Masir 并允许 helper 后，应存在：

- `/Library/LaunchDaemons/com.masir.masird.plist`
- `/Library/PrivilegedHelperTools/masir/Masir`
- `~/.local/bin/masir -> /Applications/Masir.app/Contents/Resources/bin/masir`

Masir 的订阅和运行配置位于
`~/Library/Application Support/masir`。它们包含敏感信息，不提交到仓库；
重装前可用 `../backup-secrets.sh` 导出，或重装后重新登录/导入订阅。

## 可选更新

脚本默认固定版本，保证重装可复现；需要升级时可用环境变量覆盖，例如：

```sh
GILIGILI_VERSION=0.1.21 ./install-giligili.sh
MASIR_VERSION=0.1.14 ./install-masir.sh
ANYSEARCH_VERSION=4.0.0 ./install-anysearch.sh
```

`FORCE=1` 可强制重装 GiliGili / Masir。
