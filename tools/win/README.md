# tools/win — Windows 侧 WinUsb / 刷机脚本

这些脚本通过 WinUsb 直接和驻留 `xnuloader` 对话，实现 fastboot 风格的命令通道：上传镜像、启动内核、抓日志与截图、USB 端点恢复。

## 文件

| 文件 | 用途 |
|---|---|
| `WU2.cs` | WinUsb P/Invoke 封装（`CreateFileW` / `WinUsb_*`），被 PowerShell 脚本 `Add-Type` 加载 |
| `winfbd3-local.ps1` | **常驻守护进程**：轮询 `winfb_cmd.txt`，执行命令，结果追加到 `winfb_out.txt`；支持 ramdisk / stage / run / log / screenshot / stop 等 |
| `probe_usb.ps1` | **USB 端点恢复**：对 VID/PID 匹配的设备执行 ResetPipe / AbortPipe，唤醒 `oem run` 后失联的端点 |
| `winfb_send.ps1` | 一次性命令发送器（不依赖守护进程） |
| `raw2png.py` | 把 loader 帧缓冲 raw（BGRA 1080×2340，stride=width*4）转成 PNG，纯标准库实现 |

## 适配自己的设备

1. 修改三个脚本里的 `$path`（设备接口路径）：改 VID / PID 与接口 GUID。默认值为 `VID_18D1&PID_D00D`，GUID 需换成自己设备管理器里的值。
2. `raw2png.py` 里的 `W, H` 改成自己屏幕的宽高。
3. 若端点地址不是 `EPIN=0x81` / `EPOUT=0x01`，同步修改。

## 典型用法

```powershell
# 1. 启动守护进程（保持单一实例）
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
& "$env:CAS_ROOT\tools\win\winfbd3-local.ps1"

# 2. 发命令：写 winfb_cmd.txt，看 winfb_out.txt
#    （详见 docs/user-guide.md §2）

# 3. 端点失联时先停守护进程，再恢复
& "$env:CAS_ROOT\tools\win\probe_usb.ps1"
# 成功标志：resp=OKAYrunning 0 0
```

## 已知修正

- `winfbd3-local.ps1` 的 `result` 命令改用 `getvar:result`（fastboot 用冒号，不是空格），修复 `FAILunknown command`。
- `probe_usb.ps1` 移除了对未声明的 `WinUsb_GetDescriptor` 的调用，恢复流程不再报错。
- `Remove-Item` 使用 `Microsoft.PowerShell.Management\` 全限定名，绕开 Windows 安全钩子。

## 安全提示

- 这些脚本直接操作 USB 设备，请确保只在目标设备上使用。
- 刷机前确认设备已进 `xnuloader`，且 `getvar:result` 状态明确。
- 重刷前必须先 `stop` 运行中的内核，否则 stage“成功”但不生效。
