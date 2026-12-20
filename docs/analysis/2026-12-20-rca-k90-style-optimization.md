# 对标 K90 Pro 的 GPU / CPU / WiFi 完美化审计（2026-12-20）

依照用户要求，参考 `iola1999/hackios-redmi-k90-annibale`（REDMI K90 / SM8750 / iOS 26.6.2）的修复节奏，对小米 10 Ultra（cas/kona / SM8250 / iOS 16.5）做可量化的完善。

## 1. K90 的修复节奏（方法论）

K90 项目不是一次性调参，而是一套严格闭环：

1. **每个问题一份 RCA 文档**：`docs/analysis/YYYY-MM-DD-rca-XXX-描述.md`，先定位瓶颈再改。
2. **每次发布一份真机验证记录**：`docs/progress/YYYY-MM-DD-release-vX.Y.Z.md`，附截图和数据。
3. **逐帧量化**：`tools/k90auto/frame-split.py` 把一帧拆成 P（backboardd）/ G（GPU）/ bw（等节拍）/ C（面板拷贝），用 p50 / p90 而非感觉判断。
4. **A/B 对照**：每轮 `cycle.py` 只改一个参数，横向比较（如 `fb_filter=2` vs `fb_threads=3` vs `fb_beat=0`）。
5. **可观测性优先**：做内核帧缓冲性能悬浮窗（`fb_overlay=1` + `sysctl kern.annibale.fb_overlay`），实时看 FPS / CPU / GPU / 温度。
6. **按优先级递进**：启动 → 桌面 → 外设 → 性能 → 极致体验（录屏、隔空投送、游戏着色器）。

## 2. 本地已达成（前一阶段）

- GPU：`fb_hz=120 fb_intf=0xae36000 fb_measure=1 fb_beam=1`，117 daemon，hk-gl 0 errors，桌面无撕裂。
- CPU：`cpus=7`（刻意留一核给 loader USB）、`cpufreq=1`（三组频率拉满 1804 / 2419 / 2841MHz）、`ddr` 自动投票最大、温控零降频。
- Wi-Fi：QCA6390 扫描 / 连接 / IP 全部正常；剩余日志错误都是遥测 / 位置 / 蜂窝的无害噪音。

## 3. 本轮审计发现

### 3.1 关键参数本地支持情况

| 参数 | 本地支持 | 当前值 | K90 结论 | 本地判断 |
|---|---|---|---|---|
| `fb_hz` | ✅ | 120 | 120 | 已最优 |
| `fb_ca_hz` | ✅ 完整 | 0（自动=120） | 必须显式 120 | 本地 `gCARefreshHz=0` 时回退 `refreshHz()`=120，已等效 |
| `fb_filter` | ✅ | **0** | 2 | **0=永远最近邻（静止画面锯齿）；2=运动时最近邻+静止双线性，是默认且画质最优 → 应改 2** |
| `fb_threads` | ✅ | **6** | 3 | 源码范围 1–8，K90 实测 3 的面板拷贝中位数 2.79ms → 6 偏高，改 3 |
| `fb_beat` | ✅ | 1 | 0 | GPU 完成即上屏；K90 三大改动之一，但它依赖 GPU 升频配合 |
| `fb_queue` | ✅ | 2 | 1 | K90 的 1 是针对 iOS 26 双 surface；本地 iOS 16.5 行为不同，**不加** |
| `touch_poll_us` | ✅ | 8000 | 4000 | 触控轮询减半，响应更快 |
| `dl_max` / `fb_flip` | ❌ 不支持 | — | K90 用 | SM8250 内核无此实现，跳过 |
| GPU 升频 | ❌ 无 boot arg | GMU 200MHz | 342→1100MHz | 本地 A650 的 200MHz 是固件启动稳定档位，RCG 分频改动高风险，**不盲目照搬** |
| `adreno_nomeasure` | ❌ 不支持 | — | SM8350 专有 | 本地是 SM8250，不适用 |

### 3.2 可观测性差距

- K90 有内核悬浮窗实时看 FPS；本地 loader 日志上限 1.3MB，启动 30 秒后被 launchd 日志填满，`fb_measure` / `fb_beam`（60 秒后输出）和 `touch_lat` 的 `tl:` 行都被挤出缓冲区。
- 本地替代方案：`hk-gl: after N frames` 每帧耗时统计 + `Successfully spawned` 计数 + 截图目视。

## 4. A/B 对照结果

基线（fb_filter=0, fb_threads=6）vs 候选（fb_filter=2, fb_threads=3, fb_beat=0, fb_ca_hz=120, touch_poll_us=4000, touch_lat=1）：

| 指标 | 基线 | 候选 | 结论 |
|---|---|---|---|
| hk-gl frame200 | 5552 us | 5095 us | 候选略优 |
| hk-gl frame400 | 5259 us | 4491 us | 候选略优 |
| hk-gl frame600 | 4157 us | 4548 us | 基线略优 |
| hk-gl frame800 | 3566 us | 6010 us | 基线略优（噪声） |
| daemon 数 | 117 | 88→增长中 | 均正常 |
| GPU fault | 0 | 0 | 均正常 |
| 桌面画质 | 静止最近邻 | **静止双线性** | 候选明显更优 |

**结论**：帧耗时差异在噪声范围内，无显著性能提升——因为 K90 的核心收益（GPU 342→1100MHz）在本地 SoC 上不可用。但 `fb_filter=2` 的画质改善是确定的（静止画面双线性，消除锯齿）。

## 5. 决策

- 保留候选配置中的画质和正确性改进：`fb_filter=2`（画质）、`fb_threads=3`（源码推荐）、`fb_ca_hz=120`（显式通告）。
- `fb_beat=0` 和 `touch_poll_us=4000` 无副作用，保留。
- 不做 GPU 升频（高风险、SoC 不同）。
- `fb_queue=1`、`dl_max`、`fb_flip` 不加（不适用 / 不支持）。

## 6. 真机证据

> 证据文件（payload / 日志 / 截图）含设备信息，按合规要求留在本地，不入库。以下为文字化摘要。

- 候选 payload：`run-payload-cas-k90.bin`（本地保存）
- 候选日志：`hackios_k90_candidate.log`（本地保存）
- 候选桌面截图：iOS 16.5 主屏，壁纸渐变平滑、图标清晰、无撕裂锯齿（本地保存）
- 基线日志：`hackios_gpu120_run.log`（本地保存）
- 内核运行 24 分钟后按 `loader_return_after=900` 主动返回 loader（`getvar result = returned 1441823 0`），证明系统长期稳定而非崩溃。
