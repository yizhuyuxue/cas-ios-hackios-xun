# cas-ios-hackios-xun

HackiOS / XNU 在 **小米 10 Ultra（cas / kona，Qualcomm SM8250）** 上的真机 RAM boot 移植记录与可复用工具。

> 本项目通过 WinUsb + xnuloader 把内核与 APFS 镜像直接下载到设备内存中启动，已进入完整的 **iOS 16.5 桌面**（SpringBoard / backboardd / 100+ daemon / GPU 正常）。

## 合规声明

**本仓库不包含任何 Apple 版权文件或从 IPSW 提取的产物。**

- 不上传 `system.apfs`、`root.apfs`、dyld shared cache、内核二进制、payload 等大文件。
- 不上传任何设备的序列号、IMEI、Wi-Fi MAC、已连接 SSID 等隐私数据。
- 仓库内容仅限：文档、脚本、配置模板、补丁说明。
- 使用者需自行准备 Apple 设备与合法获取的固件，在本地合成所需镜像。

## 当前状态

| 子系统 | 状态 | 说明 |
|---|---|---|
| 启动链 | ✅ 已通 | xnuloader → kernel → launchd → `/hackios/sbin/init` → launchd.ios → 桌面 |
| 显示 / GPU | ✅ 已通 | 120Hz，Adreno 650，`fb_beam` 防撕裂，`fb_filter=2` 画质最优 |
| 触控 / 按键 / 振动 | ✅ 已通 | `umi_touch` / `umi_keys` / `umi_haptic` |
| 电池 / 音频 / 温控 | ✅ 已通 | `battery` / `sound=4` / `thermal` |
| Wi-Fi | ✅ 已通 | QCA6390 / ath11k，扫描与连接正常 |
| 蓝牙 | ✅ 已通 | `umi_bt=1` |
| CPU 调频 | ✅ 已通 | `cpus=7`（留一核给 loader USB），`cpufreq=1` 三组频率拉满 |
| 运行中抓取 | ✅ 已通 | 内核日志 / 截图 / 内存图可从运行中的系统取回 |
| 蜂窝 | ⚠️ 未验证 | 无 SIM 环境，未做端到端验证 |

## 目录结构

```
.
├── README.md                          # 本文件：概况 + 状态 + 快速开始
├── CHANGELOG.md                       # 变更记录
├── AGENTS.md                          # 维护规则（分支 / 提交 / 文档 / 真机流程）
├── LICENSE                            # 仅覆盖本仓库自身代码与文档
├── .gitignore                         # 排除大文件 / Apple 产物 / 隐私数据
├── device/
│   └── device.conf.example            # 设备参数模板（地址 + 启动参数，需本地填写）
├── docs/
│   ├── README.md                      # 文档总索引
│   ├── user-guide.md                  # 刷机与优化参考手册
│   ├── boot-args.md                   # 启动参数目录
│   ├── analysis/                      # 根因分析与实测数据
│   │   └── 2026-12-20-rca-k90-style-optimization.md
│   └── reference/
│       └── github-reuse-guide.md      # 可复用仓库指南
└── tools/
    └── win/                           # Windows 侧 WinUsb / 刷机脚本
        ├── README.md
        ├── WU2.cs
        ├── winfbd3-local.ps1
        ├── probe_usb.ps1
        ├── winfb_send.ps1
        └── raw2png.py
```

## 快速开始

1. 读 [用户手册](docs/user-guide.md) 了解文件清单、命令集与完整刷机流程。
2. 读 [启动参数目录](docs/boot-args.md) 理解每个 boot arg 的来源与取舍。
3. Windows 侧工具见 [tools/win](tools/win/README.md)：常驻守护进程、USB 恢复、raw→PNG 转换。
4. 想在自己的芯片上复现？看 [可复用仓库指南](docs/reference/github-reuse-guide.md)。
5. 技术决策与根因分析见 [docs/analysis](docs/analysis/)。

## 参考项目

| 项目 | 学什么 |
|---|---|
| `iola1999/hackios-redmi-k90-annibale` | 仓库组织、AGENTS.md 规则、RCA + progress 文档体系、逐帧量化、性能悬浮窗 |
| `mingmingzhichu/hackios-hotdogb` | 同代芯片的 UEFI 平台包、boot.img v2/4096、device.conf、CI 工作流 |
| `coldreset/hackios-mars` | CHANGELOG 写法、GPU 120Hz 参数、WiFi controller 地址修复 |
| 上游 `hakios-xnu-kernel-main/docs/` | boot-args.md / reference/metal.md / porting/index.md，参数权威来源 |

## 许可

见 [LICENSE](LICENSE)（仅覆盖本仓库自身代码与文档；Apple 相关素材不在本仓库内）。
