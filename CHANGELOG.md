# 变更记录

本文件按版本记录对使用者有意义的改动。格式参考 `coldreset/hackios-mars`。

## v0.1.0 — 2026-12-20

首次公开仓库骨架，从本地真机验证过的移植中提炼可复用资产。

### 新增

- 项目概况、当前状态表、合规声明（[README.md](README.md)）。
- 维护规则：分支 / 提交粒度 / RCA 工作流 / 真机验证纪律（[AGENTS.md](AGENTS.md)）。
- 刷机与优化参考手册：文件清单、命令集、payload 构建、boot args、状态判读、环境坑（[docs/user-guide.md](docs/user-guide.md)）。
- 启动参数目录：逐项来源、取值、坑（[docs/boot-args.md](docs/boot-args.md)）。
- 可复用仓库指南：从 K90 / hotdogb / mars 提炼的仓库组织与证据驱动方法（[docs/reference/github-reuse-guide.md](docs/reference/github-reuse-guide.md)）。
- 对标 K90 的 GPU / CPU / WiFi 完善化 RCA 与 A/B 数据（[docs/analysis/2026-12-20-rca-k90-style-optimization.md](docs/analysis/2026-12-20-rca-k90-style-optimization.md)）。
- Windows 侧 WinUsb 工具：`WU2.cs`、`winfbd3-local.ps1`、`probe_usb.ps1`、`winfb_send.ps1`、`raw2png.py`。
- 设备配置模板 `device/device.conf.example`。
- `.gitignore`：排除大文件、Apple 产物、隐私数据、本地临时文件。

### 修复（本地验证过，随工具一并沉淀）

- `winfbd3-local.ps1` 的 `result` 命令：改用 `getvar:result`（fastboot 协议冒号形式），修复空参数导致的 `FAILunknown command`。
- `probe_usb.ps1`：移除对未声明的 `WinUsb_GetDescriptor` 的调用，恢复流程不再报错。
- 构建脚本中的 `LaunchDaemons` 符号链接：过滤掉遮蔽它的目录行，解决 launchd 零 daemon 问题（见 RCA 文档）。

### 未包含

Apple 版权文件、IPSW 提取产物、APFS 镜像、payload、内核二进制、日志、截图、设备隐私数据。这些需使用者在本地自行准备。
