# 启动参数目录

每个参数记录：来源、作用、当前取值、坑。参数通过 payload 的 `cmdline` 项传入，改 boot args 无需重编内核。

## 当前最优组合

```
loader_return_after=900 epoch=<EPOCH> sb_delay=8 bootcpu=7 cpus=7
umi_touch=1 umi_keys=1 umi_haptic=5 umi_bt=1 battery=1
adsp=1 adsp_umi=1 sound=4 thermal=1 gpu=1 wifi=1 wifi_mac=<YOUR_WIFI_MAC>
fb_scan=1 fbscale=3 fb_hz=120 fb_ca_hz=120 fb_intf=0xae36000
fb_measure=1 fb_beam=1 fb_beat=0 fb_filter=2 fb_threads=3
touch_poll_us=4000 touch_lat=1
cpufreq=1 ufs=2 ufs_write=1 var_store=1 darwin_file=1 darwin_blocks=33554432
```

## 启动与 CPU

| 参数 | 值 | 说明 / 坑 |
|---|---|---|
| `bootcpu=7 cpus=7` | 7 | **刻意留一核给 loader 跑 USB**，才有运行中抓日志 / 截图能力；改 8 会失去该能力 |
| `cpufreq=1` | 1 | **不是 2！** 2 会额外触发 membench。1 拉满三组频率 1804 / 2419 / 2841MHz |
| `loader_return_after=900` | 900 | 15 分钟后内核主动返回 loader，是长期稳定证据（非崩溃） |
| `epoch` | `<EPOCH>` | 时间戳，真机 A/B 时固定便于对照 |
| `sb_delay=8` | 8 | SpringBoard 启动延迟，实测值 |

## 显示 / GPU

| 参数 | 值 | 说明 / 坑 |
|---|---|---|
| `fb_hz=120` | 120 | 面板实测 119.93fps（设备树 dsc_vid 1080×2400@120）；默认 60 浪费一半 |
| `fb_ca_hz=120` | 120 | 通告 CoreAnimation。源码中 `=0` 时自动回退 `fb_hz`，显式写等价更清晰 |
| `fb_intf=0xae36000` | 地址 | DPU INTF1，来自设备树 mdss_dsi0 / mdp_intf_base，供 `fb_beam` / `fb_measure` 读行计数器 |
| `fb_filter=2` | 2 | **0=永远最近邻（静止锯齿）；1=永远双线性（慢）；2=运动最近邻 + 静止双线性（最优）** |
| `fb_threads=3` | 3 | 1–8 有效，源码默认 3；K90 实测 3 的面板拷贝 2.79ms |
| `fb_beat=0` | 0 | GPU 完成即上屏，不等节拍（K90 三大改动之一） |
| `fb_beam=1` | 1 | 逐行哈希 + 按扫描线写帧防撕裂，有自检（计数器异常自动退回） |
| `fb_measure=1` | 1 | 输出帧耗时统计（日志缓冲区常挤出，见下） |
| `fb_scan=1` / `fbscale=3` | 1 / 3 | 扫描与缩放配置，实测稳定值 |

**不要照搬 K90 的参数**：`fb_queue=1` / `dl_max` / `fb_flip` 针对 iOS 26；GPU 升频（342→1100MHz）依赖 SM8750 Adreno 8xx，本地 A650 的 GMU 固定 200MHz 是固件启动稳定档位，无 boot arg 可调，改 RCG 分频高风险。

## 触控

| 参数 | 值 | 说明 / 坑 |
|---|---|---|
| `touch_poll_us=4000` | 4000 | 触控轮询从默认 8000 减半，响应更快 |
| `touch_lat=1` | 1 | 输出 `tl:` 帧时间线供 frames.py 分析（但日志缓冲区常挤出） |

## 外设

| 参数 | 值 | 说明 / 坑 |
|---|---|---|
| `umi_touch=1` | 1 | 触控 |
| `umi_keys=1` | 1 | 按键 |
| `umi_haptic=5` | 5 | 振动 |
| `umi_bt=1` | 1 | 蓝牙 |
| `battery=1` | 1 | 电池服务 |
| `adsp=1` / `adsp_umi=1` | 1 | DSP 与 UMI 通道 |
| `sound=4` | 4 | 音频配置档位 |
| `thermal=1` | 1 | 温控，实测零降频 |
| `gpu=1` | 1 | GPU 驱动 |
| `wifi=1` | 1 | Wi-Fi 驱动 |
| `wifi_mac` | `<YOUR_WIFI_MAC>` | **必填**，Wi-Fi 控制器地址；本地填写，绝不提交 |
| `ufs=2` / `ufs_write=1` | 2 / 1 | UFS 读写配置 |
| `var_store=1` | 1 | 变量存储 |
| `darwin_file=1` | 1 | Darwin 文件层 |
| `darwin_blocks=33554432` | 32MiB | Darwin 块缓存 |

## 可观测性限制

loader 日志缓冲区上限 **1.3MB**，启动 30 秒后被 launchd 日志填满；60 秒后才输出的 `fb_measure` / `fb_beam` 和 `touch_lat` 的 `tl:` 行会被挤出，看不到属正常。替代判据：`hk-gl: after N frames` 每帧耗时、`Successfully spawned` 计数、截图目视。
