# Windows 初始化与恢复

本目录集中存放 Windows 端的初始化脚本，对应 macOS 的 `macos/`。

## 文件

| 文件 | 用途 |
|------|------|
| `init.ps1` | 安装 Chrome、Steam、Scoop 包、WSL、电源/主题设置等 |
| `test.ps1` | 设置默认浏览器、邮件、媒体和图片关联 |
| `lock.bat` | 挂载同目录 VHDX 并用 BitLocker 解锁 |
| `流量计费.reg` | 将网络接口设置为按流量计费 |

## 使用

在仓库根目录用 PowerShell 运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\win\init.ps1
powershell -ExecutionPolicy Bypass -File .\win\test.ps1
```

`lock.bat` 会在自身所在目录（`win/`）查找 `.vhdx` 文件，因此加密盘文件需要
放在 `win/` 下，然后双击运行：

```powershell
.\win\lock.bat
```

`流量计费.reg` 双击导入即可。
