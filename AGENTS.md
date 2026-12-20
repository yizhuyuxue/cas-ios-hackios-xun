# AGENTS.md — 仓库维护规则

本文件是本仓库的维护契约。所有贡献（包括自动化 agent）必须遵守。

## 1. 合规红线（最高优先级）

- **禁止**把 Apple 版权文件、IPSW 提取产物、dyld shared cache、内核二进制、APFS 镜像、payload、大日志、截图入库。
- **禁止**把设备序列号、IMEI、Wi-Fi 出厂 MAC、已连接 SSID、本地绝对路径入库。
- 文档示例中所有设备标识与路径必须用占位符（`<YOUR_WIFI_MAC>`、`<REPO_ROOT>`、`$env:CAS_ROOT`）。
- 本仓库只放：文档、脚本、配置模板、对上游的补丁说明。

## 2. 分支

- 固定一个移植分支（如 `cas-port`），子模块与 UEFI 都用它；顶层只放文档 / 脚本 / 配置。
- 不向 `main` 直接推送未经验证的内容；`main` 只保留可复现的稳定快照。

## 3. 提交粒度与信息

- 一次提交对应一个完整阶段成果，不因少量进展或单次读数单独提交。
- 提交信息：英文 `<area>: <summary>`，小写 area、祈使语气、标题 ≤72 字符。
- 正文先因后果，每行 ≤72 字符；结尾必须有 `Tested:` 或 `Not tested:`。
- 禁止 `Co-authored-by` 等署名行。

## 4. 文档分类

| 目录 | 放什么 | 命名 |
|---|---|---|
| `docs/analysis/` | 结论、实测数据、根因分析、阴性结果 | `YYYY-MM-DD-rca-<编号>-<主题>.md` |
| `docs/progress/` | 一轮一事的实测记录、发布验证、交接 | `YYYY-MM-DD-<事件>.md` |
| `docs/plan/` | 执行安排、优先级、SOP、设计稿、路线图 | `YYYY-MM-DD-<主题>.md` 或固定名 |
| `docs/backlog/` | 未完成任务与候选，按系统分类 | `README.md` + 分类文件 |
| 根 | 概况、变更、规则、用户 / 开发指南 | 固定名 |

- `analysis` 说“是什么、为什么、证据”；`progress` 说“这一轮做了什么、结果如何”；`plan` 说“打算怎么做”。三者不要混。
- 二级标题连续编号：`## 1.`、`## 2.`……；段落 / 列表一行写完，不按字符宽度硬换行。

## 5. RCA 工作流（修复任何问题的标准动作）

1. 查背景：问题编号、历史结论、日志、符号表、计划、待办、源码、候选方案全查一遍。
2. 登记问题：写清已确认原因、候选原因、能力缺口、验收条件。
3. 定位原生契约：用反汇编 / 反编译、内核 / 驱动源码和日志找出苹果原生实现，**禁止表象 workaround**（不要“加个 sleep 就好了”）。
4. 实现 + 宿主测试：改子模块 → 宿主单元测试 → 构建内核 / 用户态 → 打包 payload。
5. 真机按轮次验证：见 §6，一轮一变量，记录数据。
6. 更新文档：`analysis` 写结论，`progress` 写这一轮，`backlog` 勾选关闭；清理隐私和临时产物。
7. 一次性入库：按 §3 提交规范合并阶段成果。

检索纪律：用 `git grep` / `git ls-files`，不用裸 `grep` 扫大目录。

## 6. 真机验证纪律

- 测试前收敛到驻留 `xnuloader`，硬校验 `result: idle`、`product: xnuloader`、常驻区为空。
- 设备命令只由单一成员串行执行，带序列号；序列号为空不发命令。
- **一轮一个变量**，相关探针合并；**一个批次最多 3 轮**，之后复盘。
- 重刷前必须先 `stop` 内核：运行时 stage 会“成功”但新 payload 不生效（实测确认）。
- 测试后默认留在 iOS 桌面；检查进程重启、GPU 停转、整屏闪烁——闪烁即紧急退回 loader。
- 声音 / 振动测试事前说明并取得同意；高耗能与高亮仅在测试期间保持。
- 结果判据：`Successfully spawned SpringBoard` + `backboardd` + daemon >100 + hk-gl `0 errors`；长期稳定看 `getvar result = returned <us> 0`。

## 7. 引用

方法论来源：`iola1999/hackios-redmi-k90-annibale`、`mingmingzhichu/hackios-hotdogb`、`coldreset/hackios-mars` 与上游 `hakios-xnu-kernel-main/docs/`。
