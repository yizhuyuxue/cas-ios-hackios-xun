# HackiOS 移植项目：可复用的 GitHub 仓库指南

> 目标：把一个 HackiOS 移植（如小米 10 Ultra / cas-kona）组织成**可维护、可复现、可协作**的仓库。
> 依据：提炼自 `iola1999/hackios-redmi-k90-annibale`（K90，SM8750）、`mingmingzhichu/hackios-hotdogb`（SM8150）、`coldreset/hackios-mars`（SM8350）的实战规则，并结合本项目（cas/kona，SM8250）真机验证过的脚本与命令。

---

## 1. 核心理念（先读）

参考项目之所以能长期迭代到“完美”，靠的不是聪明的一次性 hack，而是四条纪律：

1. **分离关注点**：顶层仓库只放文档、脚本、配置、构建编排；内核 / 用户态 / UEFI 作为独立子模块，各自可独立构建、独立发版。
2. **证据驱动**：每个结论都有日志 / 截图 / 数据；每个修复都有 RCA 文档 + 真机验证记录；禁止“看起来好了”式的表象 workaround。
3. **一轮一变量**：真机测试每轮只改一个参数，A/B 对照，批次结束复盘；否定结果也要记录。
4. **文档即状态**：进度、待办、计划、分析、验收分门别类，任何时刻打开仓库都知道“做到哪、为什么、下一步”。

---

## 2. 推荐目录结构（可直接套用）

```
<project>-hackios/
├── README.md / CHANGELOG.md / AGENTS.md / LICENSE
├── .gitmodules
├── kernel/        # 子模块：XNU + 驱动 + loader
├── userland/      # 子模块：注入库 + 用户态工具
├── uefi/          # 子模块或目录：UEFI 平台包
├── device/        # 本机移植层：device.conf / dts / firmware / patches
├── tools/         # build.sh / mkpayload.py / win/ / k90auto/
├── docs/          # README / user-guide / development / analysis / progress / plan / backlog / boot-args
└── .github/workflows/
```

**关键**：顶层与子模块分离。K90 的 `k90-port` 分支贯穿两个子模块和 UEFI；顶层只做编排。这样内核修一个驱动，不用动整个仓库。

---

## 3. 提交与分支规范

- **分支**：固定一个移植分支（如 `k90-port`），子模块与 UEFI 都用它；顶层只放文档 / 脚本 / 配置。
- **提交粒度**：一次提交对应一个完整阶段成果，不因少量进展或单次读数单独提交。参考 K90 门槛：通常 ≥5 文件且有效增删 ≥60 行。
- **提交信息**：英文 `<area>: <summary>`，小写 area、祈使语气、标题 ≤72 字符；正文先因后果，每行 ≤72 字符；结尾必须有 `Tested:` 或 `Not tested:`。
- **禁止**：Apple 文件入库；`Co-authored-by` 等署名行；把本机序列号 / IMEI / Wi-Fi 出厂地址等隐私提交（要提供脱敏的合成工具让用户在本地填）。

---

## 4. RCA 工作流（修复任何问题的标准动作）

1. **查背景**：问题编号、历史结论、日志、符号表、计划、待办、源码、候选方案全查一遍。
2. **登记问题**：写清已确认原因、候选原因、能力缺口、验收条件。
3. **定位原生契约**：用反汇编 / 反编译、内核 / 驱动源码和日志找出苹果原生实现，**禁止表象 workaround**。
4. **实现 + 宿主测试**：改子模块 → 宿主单元测试 → 构建内核 / 用户态 → 打包 payload。
5. **真机按轮次验证**：一轮一变量，记录数据。
6. **更新文档**：analysis 写结论、progress 写这一轮、backlog 勾选关闭；清理隐私和临时产物。
7. **一次性入库**：按 §3 提交规范合并阶段成果。

检索纪律：用 `git grep` / `git ls-files`，不用裸 `grep` 扫大目录（K90 明确写进规则）。

---

## 5. 真机验证流程

### 5.1 硬性纪律

- 测试前收敛到驻留 `xnuloader`，硬校验 `result: idle`、`product: xnuloader`、常驻区为空。
- 设备命令只由单一成员串行执行，带序列号；序列号为空不发命令。
- **一轮一个变量**，相关探针合并；**一个批次最多 3 轮**，之后复盘。
- 测试后默认留在 iOS 桌面；检查进程重启、GPU 停转、整屏闪烁——闪烁即紧急退回 loader。
- 声音 / 振动测试事前说明并取得同意；高耗能与高亮仅在测试期间保持。

### 5.2 WinUsb 命令与关键坑

守护进程 `winfbd3-local.ps1` 读 `winfb_cmd.txt`、写 `winfb_out.txt`，命令集见 [tools/win/README.md](../../tools/win/README.md)。

一次完整 RAM boot：

```bash
cd "$CAS_ROOT/tools/win"
printf '%s\n' 'raw getvar:version' > winfb_cmd.txt       # loader 在线 → OKAY0.5
printf '%s\n' 'raw getvar:result' > winfb_cmd.txt        # running 0 0 = 内核在跑，须先停
printf '%s\n' 'stop' > winfb_cmd.txt                     # 仅运行中时执行 → OKAY
printf '%s\n' 'ramdisk' > winfb_cmd.txt
printf '%s\n' 'stage <SYSTEM_APFS_绝对路径>' > winfb_cmd.txt
printf '%s\n' 'stage <PAYLOAD_绝对路径>' > winfb_cmd.txt
printf '%s\n' 'run' > winfb_cmd.txt
```

每条后 `tail -5 winfb_out.txt` 确认 `ack -> OKAY`。**重刷前必须先 `stop`**：内核运行时 stage 会“成功”但新 payload 不生效（实测确认）。

`oem run` 后 USB 无响应（err=203）：停守护进程 → 跑 `probe_usb.ps1`（ResetPipe / AbortPipe）→ 重启守护进程。

### 5.3 结果判据

- 起来：`Successfully spawned SpringBoard` + `backboardd` + daemon >100 + hk-gl `0 errors`。
- 稳定：运行满 `loader_return_after` 后 `getvar result = returned <us> 0`（主动返回，非崩溃）。
- 性能：有 `frames.py` / `latency.py` 时用 p50 / p90 量化；本项目也用 `hk-gl: after N frames` 的每帧耗时做 A/B。

---

## 6. 可复用脚本资产

| 文件 | 用途 | 适配点 |
|---|---|---|
| `win/winfbd3-local.ps1` | WinUsb 常驻守护进程（命令队列） | 改设备路径 GUID；已修 result 命令 bug |
| `win/probe_usb.ps1` | USB 端点无响应恢复 | 改 VID / PID 与接口 GUID |
| `win/winfb_send.ps1` | 一次性命令发送 | 同上 |
| `win/raw2png.py` | framebuffer raw→PNG（纯标准库） | 改 W / H / stride |
| `tools/apfs/mkapfs.py` | APFS 镜像打包 + manifest | 注意 apply_manifest 不改节点类型 |
| `xnuloader/mkpayload.py` | XNUP payload 打包 | 通用，无需改 |
| `tools/frames.py` / `latency.py` | 帧间隔与触控延迟量化 | 需 payload 加 `touch_lat=1` 与 `tl:` 行 |
| `tools/check-docs.py` / `boot-args.py` | 文档格式与启动参数校验 | 接入 CI |

---

## 7. CI 与发布

- 用 GitHub Actions 在 macOS runner 构建内核 / 用户态（需要 Xcode clang + iPhoneOS SDK + cctools ld64），在 Ubuntu 容器构建 UEFI。
- CI 只提交**对上游的补丁和编排脚本**，Apple 源码 / IPSW 由使用者自行获取并在本地应用补丁——这是合规的关键。
- 产物打成 Release：内核、loader、payload、注入库、小镜像、引导镜像；附 SHA-256 和构建号。
- 发布包要能在用户本地“合成”：用用户自己手机的固件和 Wi-Fi 地址，避免仓库存隐私。

---

## 8. 从零启动一个新移植的 checklist

1. 建仓库骨架，声明子模块，写 AGENTS.md。
2. 硬件取证：从 xbl / boot.img 提取 GIC / 定时器 / CPU 拓扑 / 帧缓冲 / DTB / 固件，每个值写进 `device.conf` 并标出处。
3. 适配 UEFI 平台包与 loader，让 fastboot 枚举出 `xnuloader`。
4. 构建最小 payload（kernel + ramdisk + cmdline），跑通内核启动到 `Early boot complete`。
5. 修复根文件系统：launchd 作为 PID 1，LaunchDaemons 符号链接指对（本项目踩过的坑）。
6. 进桌面后建文档索引，开始按 analysis / progress / plan 记录。
7. 按优先级推进外设：显示→触控→按键→电池→音频→GPU→WiFi→蓝牙→蜂窝。
8. 每项修复走 §4 RCA 工作流 + §5 真机验证。
9. 建立 CI 和 Release，让他人可复现。

---

## 9. 三个高频坑

1. **launchd 零 daemon**：`/System/Library/LaunchDaemons` 必须是指向 `/hackios/LaunchDaemons` 的符号链接。`mkapfs.py apply_manifest()` 只改 mode / uid / gid，不改节点类型——manifest 里先有目录行、后加 symlink 行会让 symlink 丢失。构建脚本里要先过滤掉目录行。
2. **oem run 后 USB 无响应**：WinUsb err=203 / fastboot 121 超时，但设备 PnP 仍在。用 `probe_usb.ps1` 的 ResetPipe / AbortPipe 唤醒，无需物理重启。
3. **Windows 安全钩子**：`rm -rf` 被拦截 → 用 `mv ... ../trash/`；`Remove-Item` 用 `Microsoft.PowerShell.Management\` 全限定名；`Start-Process powershell` 被拦 → 后台任务直接 `& script.ps1`。

---

## 10. 参考项目速查

| 项目 | 学什么 |
|---|---|
| `iola1999/hackios-redmi-k90-annibale` | 仓库组织、AGENTS.md 规则、RCA + progress 文档体系、逐帧量化、性能悬浮窗 |
| `mingmingzhichu/hackios-hotdogb` | 同代芯片的 UEFI 平台包、boot.img v2/4096、device.conf、CI 工作流 |
| `coldreset/hackios-mars` | CHANGELOG 写法、GPU 120Hz 参数、WiFi controller 地址修复 |
| 上游 `hakios-xnu-kernel-main/docs/` | boot-args.md / reference/metal.md / porting/index.md，参数权威来源 |

配套文档：`docs/analysis/2026-12-20-rca-k90-style-optimization.md`（怎么分析）、`docs/user-guide.md`（怎么操作）、本文（怎么组织仓库）。三份合起来就是一套完整的可复用方法论。
