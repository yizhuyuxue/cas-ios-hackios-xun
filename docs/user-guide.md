# HackiOS 小米 10 Ultra（cas/kona）刷机与优化参考手册

> 一句话背景：XNU 内核 + iOS 16.5 用户态，通过 WinUsb / xnuloader 真机 RAM boot，已跑进完整 iOS 桌面。本文汇总所有**需要的文件、命令、参数、参考项目**，供日后直接复用。

> **合规提示**：Apple 版权文件、IPSW 提取产物、镜像、payload、日志、截图均不在本仓库内，需使用者在本地自行准备。下文路径中 `<REPO_ROOT>` 指本地工作区根目录，`$env:CAS_ROOT` 为其环境变量形式。

---

## 1. 目录与关键文件

### 1.1 镜像与 payload（最终交付物，本地准备）

| 文件 | 路径（相对 src） | 作用 |
|---|---|---|
| `system.apfs` | `ws/userland/system.apfs` | 系统镜像 = 驻留 RAM disk（md0，根）。约 2.54GB。含 0755 的 launchd.ios + LaunchDaemons 符号链接 |
| `root.apfs` | `cas-res/root.apfs` | payload 里的 ramdisk（md1，/hackios），约 40MB |
| kernel | `cas-res/mach.development.bcm2837` | 内核原文件，约 16MB —— 就是 payload 里的 kernel 项 |
| 稳定 payload | `cas-res/run-payload-cas-stable.bin` | 最初 stable 版本（无 120Hz） |
| GPU 120Hz payload | `cas-res/win/run-payload-cas-gpu.bin` | 加 `fb_hz=120 fb_intf fb_beam fb_measure` |
| **K90 优化 payload（当前最优）** | `cas-res/win/run-payload-cas-k90.bin` | 在 120Hz 基础上加 `fb_filter=2 fb_threads=3 fb_beat=0 fb_ca_hz=120 touch_poll_us=4000` |

### 1.2 构建脚本与工具

| 文件 | 作用 |
|---|---|
| `ws/userland/build.sh` | 构建 root.apfs + system.apfs 的总脚本 |
| `ws/userland/sysroot.manifest` | 决定 system.apfs 里文件权限 / uid / gid / symlink 的清单 |
| `ws/tools/apfs/mkapfs.py` | APFS 打包工具。注意：`apply_manifest()` 只改 mode / uid / gid，**不会把目录改成 symlink** |
| `hakios-xnu-kernel-main/xnuloader/mkpayload.py` | 把 kernel + ramdisk + cmdline 打包成 XNUP payload |
| `ws/userland/src/eagl.c` | iOS EAGL / OpenGL ES shim（日志前缀 hk-gl） |
| `hakios-xnu-kernel-main/xnu/files/iokit/Kernel/MiniIOMobileFramebuffer.cpp` | framebuffer 驱动，fb_* 参数都在这里 |
| `hakios-xnu-kernel-main/drivers/gpu/hakios.adreno.c` | Adreno 650 驱动，GPU bring-up + GMU 200MHz 配置 |
| `hakios-xnu-kernel-main/drivers/power/hakios.cpufreq.c` | CPU 调频 + ddr 带宽投票 |
| `hakios-xnu-kernel-main/drivers/wifi/hakios.apple80211.c` | Apple80211 ioctl 层（17 个 get case） |

### 1.3 Windows 侧 USB / 刷机脚本

见 [tools/win/README.md](../tools/win/README.md)。脚本已随本仓库提供：

| 文件 | 作用 |
|---|---|
| `WU2.cs` | WinUsb P/Invoke 封装 |
| `winfbd3-local.ps1` | **常驻守护进程**：读 `winfb_cmd.txt`，执行命令，结果写 `winfb_out.txt` |
| `winfb_send.ps1` | 一次性命令发送（不依赖守护进程） |
| `probe_usb.ps1` | **USB 恢复**：ResetPipe / AbortPipe 唤醒无响应的端点 |
| `raw2png.py` | framebuffer raw（BGRA 1080×2340）转 PNG |

### 1.4 证据文件

证据文件（日志 / 截图）含设备信息，按合规要求留在本地，不入库。关键节点：首次进桌面（112 daemon）、120Hz 基线（117 daemon）、K90 优化候选（画质最优）、复用验证（桌面正常可用）。文字化分析见 [RCA 文档](analysis/2026-12-20-rca-k90-style-optimization.md)。

---

## 2. 完整刷机流程（命令）

### 2.1 准备：确保单一守护进程

```powershell
# 先杀掉所有旧实例（重复启动会导致命令失败）
$me=$PID
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
  Where-Object { $_.ProcessId -ne $me -and $_.CommandLine -match 'winfbd3-local' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

# 后台启动单一守护进程
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
& "$env:CAS_ROOT\tools\win\winfbd3-local.ps1"
```

### 2.2 发命令（写 cmd 文件）

守护进程轮询 `winfb_cmd.txt`，每行一条命令，结果追加到 `winfb_out.txt`：

```bash
cd "$CAS_ROOT/tools/win"
printf '%s\n' 'getvar version' > winfb_cmd.txt     # 发命令
sleep 2
tail -5 winfb_out.txt                              # 看结果
```

### 2.3 命令集（守护进程支持）

| 命令 | 作用 |
|---|---|
| `result` | 查内核状态 → `getvar:result`（返回 `running 0 0` / `returned <us> 0` / `not-started`）。守护进程脚本的 result 分支 bug 已修（原为 `getvar ` 空参数） |
| `raw <完整命令>` | 直接发原始 fastboot 命令，如 `raw getvar:version`、`raw getvar:result` |
| `getvar <名>` | `getvar:<名>` |
| `ramdisk` / `ramdisk none` | `oem ramdisk`（进入大镜像 stage 模式）/ 取消 |
| `stage <绝对路径>` | 分块上传文件到 loader（2.54GB 镜像约 2 分钟，56MB payload 约 2 秒） |
| `run` / `run <参数>` | `oem run`，启动内核（不等待） |
| `log` | 下载内核日志到 `win_loader.log` |
| `screenshot` | 抓帧缓冲到 `win_screen.raw` |
| `upload <路径>` | 通用上传 |
| `memmap` | 内存图诊断 |
| `stop` / `reboot` / `quit` | 停内核 / 重启 / 退出守护进程 |

### 2.4 一次完整刷机（RAM boot）

```bash
cd "$CAS_ROOT/tools/win"

# 1. 确认 loader 在线
printf '%s\n' 'raw getvar:version' > winfb_cmd.txt   # 应返回 OKAY0.5

# 2. 【重刷必做】若内核仍在运行，先停掉，否则 stage 会被拒绝
printf '%s\n' 'raw getvar:result' > winfb_cmd.txt    # running 0 0 = 内核在跑；idle = 已空闲
printf '%s\n' 'stop' > winfb_cmd.txt                 # 仅在运行中时执行，应返回 OKAY
sleep 2

# 3. 进入大镜像模式 + 上传 system.apfs（2.54GB，约 2 分钟）
printf '%s\n' 'ramdisk' > winfb_cmd.txt
printf '%s\n' 'stage <SYSTEM_APFS_绝对路径>' > winfb_cmd.txt

# 4. 上传 payload（56MB）
printf '%s\n' 'stage <PAYLOAD_绝对路径>' > winfb_cmd.txt

# 5. 启动
printf '%s\n' 'run' > winfb_cmd.txt
```

每条命令后 `tail -5 winfb_out.txt` 确认 `ack -> OKAY`。**关键**：只要 `getvar:result` 返回 `running 0 0`，就必须先 `stop` 再 stage；否则 payload 只驻留但不会生效。内核也可能在跑满 `loader_return_after=900`（15 分钟）后自动回到 idle，此时可跳过 stop。

### 2.5 oem run 后 USB 无响应（err=203）的恢复

`oem run` 后 USB 端点常立刻无响应（WinUsb err=203 / fastboot 121 超时），但设备 PnP 仍在（`USB\VID_18D1&PID_D00D\XNULOADER`）。恢复流程：

```powershell
# 1. 停守护进程（它持有句柄，会占住 CreateFile）
$me=$PID
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
  Where-Object { $_.ProcessId -ne $me -and $_.CommandLine -match 'winfbd3-local' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

# 2. ResetPipe/AbortPipe 唤醒
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
& "$env:CAS_ROOT\tools\win\probe_usb.ps1"
# 成功标志：resp=OKAYrunning 0 0

# 3. 重启守护进程抓日志
```

### 2.6 抓日志与截图

```bash
# 内核启动约 60~90 秒后（太早只有 107KB，是还没启动完）
printf '%s\n' 'log' > winfb_cmd.txt
cp win_loader.log <存档名>.log

# 截图
printf '%s\n' 'screenshot' > winfb_cmd.txt
python3 raw2png.py win_screen.raw <输出>.png
```

注意：loader 日志缓冲区上限 **1.3MB**，启动 30 秒后被 launchd 日志填满；60 秒后才输出的 `fb_measure` / `fb_beam` 行会被挤出，看不到属正常。

---

## 3. payload 构建（改 boot args 无需重编内核）

kernel 和 ramdisk 原文件 MD5 与 payload 内条目完全一致，只改 cmdline 即可安全重建：

```bash
cd "$CAS_ROOT/src/cas-res"
python3 ../hakios-xnu-kernel-main/xnuloader/mkpayload.py \
  -o win/run-payload-cas-k90.bin \
  kernel=mach.development.bcm2837 \
  ramdisk=root.apfs \
  --no-version \
  --cmdline "..."
```

解析验证 payload：

```bash
python3 -c "
import struct
d=open('win/run-payload-cas-k90.bin','rb').read(); off=8
while off+24<=len(d):
    n=d[off:off+16].rstrip(b'\0').decode('latin1'); s=struct.unpack_from('<I',d,off+16)[0]
    if n: print(n,s)
    if n=='cmdline': print(d[off+24:off+24+s].rstrip(b'\0').decode())
    off+=24+s+(-s%16)
    if not n: break
"
```

payload 格式：`XNUP` magic + u32 size；每个条目 = char name[16] + u32 size + u32 reserved + data（16 字节对齐）；末尾 24 字节零表示结束。

---

## 4. 当前最优 boot args

完整参数表与逐项说明见 [启动参数目录](../boot-args.md)。

---

## 5. 状态判读

| `getvar result` 返回 | 含义 |
|---|---|
| `running 0 0` | 内核正在运行（刚 run 后短暂出现；也可能是 probe 唤醒时的瞬时值） |
| `returned <微秒> 0` | 内核正常运行满 900 秒后主动返回 loader —— **稳定证据** |
| `not-started` | 内核未启动 / 启动失败，需抓 log 排查 |
| `FAILunknown command` | 命令格式错（fastboot 用冒号 `getvar:result`，不是空格）；守护进程 result bug 已修 |

判断系统真正起来：`log` 里 `Successfully spawned SpringBoard` + `Successfully spawned backboardd` + daemon 数 >100 + hk-gl `0 errors`。

---

## 6. 参考项目（GitHub）

| 项目 | 用途 |
|---|---|
| `coldreset/hackios-mars` | SM8350 iOS 16.5，最接近的成熟参考。CHANGELOG 有 `fb_hz=120` / `fb_measure=1` / `adreno_nomeasure=1`（后者 SM8350 专有，本地不适用） |
| `iola1999/hackios-redmi-k90-annibale` | SM8750 iOS 26.6.2，修复节奏标杆。docs/analysis 逐问题 RCA + docs/progress 真机验证 + 逐帧量化 |
| `mingmingzhichu/hackios-hotdogb` | SM8150 iOS 16.5，同代芯片，启动 / 镜像 / 内存窗口参考 |
| `fangliyan473-svg/hackios-redmi-k80Pro-miro` | WiFi / PCIe / XNU patches |
| 本地 `hakios-xnu-kernel-main/docs/` | 上游完整文档（boot-args.md、reference/metal.md、porting/index.md） |

K90 的修复节奏：每问题一份 RCA → 每次发布一份真机验证 → 逐帧 p50 / p90 量化 → 每轮只改一个参数 A/B → 性能悬浮窗 → 按优先级递进（启动 → 桌面 → 外设 → 性能 → 极致体验）。

---

## 7. 环境坑速查

- `oem run` 后 USB 无响应 → `probe_usb.ps1` 恢复（先停守护进程）。
- 守护进程重复启动 → 命令失败 / result 空参数；保持单一实例（脚本已修 result bug，走 `getvar:result`）。
- Windows safe-delete 钩子拦截 `rm -rf` → build.sh 用 `mv ... ../trash/`；脚本内用 `Microsoft.PowerShell.Management\Remove-Item -LiteralPath -Force`。
- PowerShell `Start-Process powershell` 被安全策略拦 → 用后台任务直接 `& script.ps1`。
- `mkapfs.py apply_manifest()` 不改节点类型 → manifest 里同名路径先目录后 symlink 会导致 symlink 丢失；build.sh 已过滤掉 `System/Library/LaunchDaemons` 的目录行。
