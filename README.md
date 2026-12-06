# WEED PLAN.MD

**English:** A flat, risk-calibrated Markdown workflow pack and deterministic gate kit for AI coding agents — zero ceremony for small edits, locked evidence for high-impact changes.

让 AI 改一行按钮圆角，它非要拉着你建基线、填交接卡、走全套审批；让它改一个全局 Theme Token，它又因为“只动了一个 CSS 文件”直接跳过回归测试，结果全站颜色和布局一起崩掉。写得越规矩的超级提示词，聊到中段照样被 AI 忘光；而一旦遇到真正需要大刀阔斧重构或提速百倍的任务，死板的“最小修改”原则又会把它锁死在微创补丁里。

**WEED PLAN.MD v2** 按真实工程痛点推倒重来：不塞 800 行“圣经”，而是用 **1 份 ≤100 行的常驻内核 + 4 份扁平单跳手册 + 10 支确定性脚本**，把**改动有多大（Effort）**、**炸伤面有多广（Risk）**、**允许怎么改（Mode）**以及**谁拿什么证据当裁判（Verdict）**彻底算清楚。

先看：[v2 的六个关键机制](#六个关键设计) · [三步快速上手](#三步快速上手) · [文件与脚本地图](#文件与脚本地图) · [仓库自检](#仓库自检与边界) · [分类总览](./分类总览.md)

> [!TIP]
> 开新项目时，把 [`开设项目时直接拖动/`](./开设项目时直接拖动/README.md) 整个复制进目标项目根目录并改名为 `项目工作流`（含 18 个同步好的运行文件 + 说明），运行一次安装器即可开干。

---

## 六个关键设计

### 1. 把「风险」和「工作量」拆开算，改完再用机械 Diff 兜底

“改了几个文件、多少行”决定要不要写计划和开交接卡（**工作量 `E1–E3`**）；“会不会炸伤公共路径或不可逆状态”决定对齐多深、跑几级测试和几层看门狗（**风险 `R0–R3`**）。两者正交，互不绑架：

| 真实场景 | 旧版“看行数一刀切”的坑 | v2 双轴与动态升级结果 |
| :--- | :--- | :--- |
| **改 1 个按钮圆角** | 被迫读多份文档、捕基线、跑全套门禁 | **`R0 / E1`**：在 [`核心守则.md`](./核心守则.md) 内 **0 跳转、零前置仪式**，1–2 行复述后直接改完收工 |
| **改 1 个全局 `theme.css`** | 因为只改 1 个文件被误判成“小改”，直接漏检 | **`E1 / R2`**：即便先按 `R0` 报，改后 [`diff_risk_check.sh`](./scripts/diff_risk_check.sh) 命中 `*theme*`/`*tokens*` 或契约 `L2-PATH-*` 立刻亮红灯 **`Exit 110`**，按 `final_risk = max(预估, 实测)` 补齐验证；改前对齐也随风险加深（`R1` 4 行紧凑对齐，`R2+/M3/M4` 用大白话复述消歧、向深查漏不向宽扩项） |
| **改 200 行独立文档/单测** | 被抬进最高级审批流，拖慢整轮节奏 | **`E2 / R1`**：工作量上升到 `E2`，风险仍停在 `R1` 机械门禁，不虚增 `R2/R3` 人工审批与洁净室审查 |

### 2. 四种变更模式：该止血止血，该破局破局

| 模式 | 适用场景 | 允许改动边界 |
| :--- | :--- | :--- |
| **`M1` 紧急止血** | 线上故障或阻塞性回归需立刻恢复 | 最窄安全止血补丁，但**必须**留下可追踪技术债标记与根因线索 |
| **`M2` 根因修复** | 缺陷根因在上下游状态或架构传导 | 遵守**因果链最小集**：允许改已复现 `根因 → 传导 → 症状` 链路上的相关模块，但严禁顺手清理无关代码 |
| **`M3` 技术债治理** | 行为等价的结构重整与解耦 | 表征测试先护航、单独立项，绝不偷渡进日常修复（默认 `>=R2`） |
| **`M4` 高标攻坚** | 100x 提速、删掉一半代码库、Bug 转属性测试、隐式不变量证明或找反例 | 走 **4-Gate 科学闭环**，沙盒内放手重写或大删，由不可篡改的外部尺子托底（默认 `R3`） |

`M4` 受 Lauren Tan（`@poteto`）在 [X 原帖](https://x.com/poteto/status/2126754224843473374) 中提出的四类高标提示启发，并结合了 Cursor [`pstack`](https://github.com/cursor/plugins/blob/main/pstack/docs/guide/02-poteto-mode.md) 中 `/reframe` 与 `/sharpen`（*"deeper but not bigger"*，追问 *"what other than you or the agent would show the result is right"*）的验证思想——在 [`高标攻坚手册.md`](./高标攻坚手册.md) 里把大胆假设关进科学笼子：

1. **Gate 0 物理可行性快败门**：先跑真实 Profiling 与依赖拓扑测绘，按阿姆达尔定律和 I/O 下限算天花板；如果 95% 耗时在外部数据库 RTT，纯改应用层不可能提速 100x，**立刻停手并交付实测瓶颈和可行替代方案**，不许吹牛造假。
2. **Gate 1 锁定不可篡改的外部 Oracle**：写好差分对比语料、属性测试或固定基准，由 [`capture_baseline.sh`](./scripts/capture_baseline.sh) 算死 **`oracle.sha256`**——探索阶段作者敢改测试尺子一字节，门禁直接 **`Exit 104 FAIL`**。
3. **Gate 2 沙盒/分支激进探索**：有了尺子兜底，在独立分支或 worktree 里放手换算法、改数据布局、整块剥离冗余。
4. **Gate 3 携证交付与可逆切换**：拿差分 `divergences == 0`、同硬件 p50/p95/p99 基准、修复前必败的反例 shrink 记录与一键切回预案交卷；没到 100x 但实测快了 18x，就老实报 18x 并标 `PARTIAL` 交用户拍板。

### 3. 4 轮进展感知熔断：区分“在逼近根因”和“原地瞎打转”

硬 Bug 常常第 1 轮才把问题复现住，第 2 轮才摸到真正的传导链，死板的“连败 2 次强制停手”经常刚好卡在收敛前夕。

[`fix_attempt.sh`](./scripts/fix_attempt.sh) 把硬上限放到 **4 轮**，并强制每轮在排障日志记三件事：**`假设 → 新实测证据 → 本轮证伪了什么`**。只要每一轮都在排除错误空间就继续推进；一旦撞上三条反空转红线立刻跳闸：
- **`Exit 201` 代码震荡**：当前代码状态指纹撞上之前某一轮（`A → B → A` 来回改）。
- **`Exit 203` 零信息增益**：连续两轮冒出完全相同的错误签名，且没有新证伪任何假设。
- **`Exit 204` 猜测补丁膨胀**：上一轮失败补丁不回退，脏文件数还在继续扩张。
- **`Exit 202` 硬上限**：满 4 轮（可配 `MAX_ATTEMPTS`）仍未收敛，汇总已验证事实与已证伪路径交用户决策。

脚本默认只写本地排障日志，不再擅自往你的 Git 历史里塞 `git commit --no-verify` 临时提交。

### 4. 三级认知契约：防过时锁死，也防 AI 把猜测洗白成铁律

项目契约（`.agents/PROJECT_CONTRACT.md`）按**认知来源**物理拆成三张表，不同来源绝不同权：

| 层级 | 来源 | 效力与防呆机制 |
| :--- | :--- | :--- |
| **`L1` 用户规范** | `user` | **强门禁**：第一要义、质量排序、禁破不变量。基线阶段单独锁定 `l1_contract.sha256`，AI 未获批准改一个字就触发 `Exit 104` |
| **`L2` 代码实测** | `code` / `test` | **客观边界**：保护路径（`L2-PATH-*`）、实测命令（`L2-CMD-*`）与架构锚点（`L2-ARCH-*`）。[`contract_check.sh`](./scripts/contract_check.sh) 自动用 `git log <last_verified>..HEAD -- <anchor>` 标出 `STALE`，**允许 AI 按现行代码实证就地刷新**，不再因为文档过期把合法改动锁死 |
| **`L3` AI 推测** | `ai` | **物理隔离，永不作为硬门禁**：仅记录待核实的意图推测或候选不变量；敢把 `L3` 或 `ai` 混进 `L1/L2` 表直接 **`Exit 107`** |

### 5. 双层看门狗 + 严格 Flake 隔离 + 四态诚实裁决

- **Layer 1 机械门禁（[`watchdog_gate.sh`](./scripts/watchdog_gate.sh)，`R1+` 必跑）**：零叙事偏差，专查测试跳测篡改（`.skip` / `.only` / `xfail`）、`L1`/`oracle.sha256` 哈希、假命令占位（`true`/`:`/`exit 0` → `Exit 106`）、基线新失败与性能退步。怀疑某个报错是环境 Flake？必须拿出含 `FLAKE_PROOF_BASIS` 且失败文件与改动符号**零交集**的 `--flake-proof` 日志——即便证实是 Flake，也只能降级为 **`PARTIAL`**，**绝不允许升格 `PASS`**。
- **Layer 2 洁净室对抗验证（仅 `R2 / R3 / M4` 触发）**：开全新上下文，**彻底剥掉作者的解释和辩护文字**，只看「原始需求 + `L1` 契约 + 裸 `git diff` + 真实命令日志」，专门找边界反例、漏网分支和顺手搭车改动。

每次交付只认四个诚实裁决：**`PASS`**（必需阶梯全跑且全绿）| **`PARTIAL`**（任一必需检查缺失、延后至 CI、无 Git 目录或含隔离 Flake）| **`FAIL`**（硬谓词违背）| **`WAIVED`**（人类明确批准豁免并落盘 ADR）。

### 6. 扁平 1-Hop 文档拓扑 + 子代理收益门禁

彻底砍掉旧版多层跳来跳去的嵌套参考目录，全套体系只留 **1 份 ≤100 行的常驻内核 [`核心守则.md`](./核心守则.md) + 4 份扁平单跳手册**：`R0` 局部小改在内核里零跳转闭环，其余任务最多按路由表跳一次；`E1` 小改动**严禁派子代理**，只有 `E2/E3` 满足“零文件重叠真并行 / 洁净室对抗 / `>20k` 大日志提纯”才允许启动。

---

## 三步快速上手

1. **拖进项目**：把 [`开设项目时直接拖动/`](./开设项目时直接拖动/README.md) 整个复制到你的项目根目录，目录改名为 **`项目工作流`**（内含同步好的 18 个运行文件 + 说明）。
2. **一行接入**：在你的项目根目录运行安装器（需 Bash 与 Perl），或在 Codex 里直接发送「帮我接入这个项目的工作流」：
   ```bash
   bash "./项目工作流/scripts/install_codex_workflow.sh"
   ```
   安装器会以字节无损方式把 0-Hop 入口（直指 `项目工作流/核心守则.md`）写入 `AGENTS.md` 或已有 `AGENTS.override.md`（并平滑迁移旧版接入区块），在缺失时生成 `.agents/PROJECT_CONTRACT.md` 草稿与 `.agents/workflow.config`；然后从项目根目录开一个新聊天即可。
3. **按风险开工**：
   - **日常小改（`R0`）**：直接告诉 AI 要改什么，无需先跑基线或填表，改完自动用 `diff_risk_check.sh` 兜底。
   - **高影响/长程项目（`R2/R3/M4`）**：让 AI 扫仓填好 `.agents/PROJECT_CONTRACT.md` 里的 `L2` 实测路径，与你确认 `L1` 红线后把 `contract_status` 改为 `CONFIRMED`（把 `.agents/PROJECT_CONTRACT.md`、`.agents/decisions/` 和 `.agents/fitness/` 纳入 Git），在 `.agents/workflow.config` 填写真实命令后跑一次：
     ```bash
     bash "./项目工作流/scripts/contract_check.sh" --require
     bash "./项目工作流/scripts/capture_baseline.sh" --strict
     ```
   - **没有 Git 的普通文件夹**：照样可用，交接卡自动落到 [`本地交接/`](./本地交接/)（`项目工作流/本地交接/TASK_CARD.md`），回退用目录快照，交付按规则诚实标 `PARTIAL`。

> [!NOTE]
> 脚本会通过 `bash -c` 执行你在 `.agents/workflow.config` 中配置的本地命令。任何破坏性回滚前都应先用 `bash "./项目工作流/scripts/rollback.sh" <target> --dry-run` 预览影响清单并经人工确认。

---

## 文件与脚本地图

仓库导航统一入口见 [`分类总览.md`](./分类总览.md)；核心运行体系由 **1 份内核 + 4 份 1-Hop 手册 + 2 份模板 + 10 支运行脚本** 组成：

| 类型 | 文件 | 职责 |
| :--- | :--- | :--- |
| **0-Hop 常驻内核** | [`核心守则.md`](./核心守则.md) | 唯一入口（≤100 行）：四态裁决格、风险×工作量查表、`M1–M4` 选择、`R0` 零仪式直通、熔断/回退底线与 1-Hop 路由 |
| **1-Hop 专项手册** | [`工程交付手册.md`](./工程交付手册.md) | `R1–R3 / E2–E3 / M1–M2`：因果链最小集、`V0–V4` 验证梯队、Flake 隔离、双层看门狗、熔断、子代理门禁、开源依赖红线与安全回退 |
| **1-Hop 专项手册** | [`高标攻坚手册.md`](./高标攻坚手册.md) | `M3` 独立重构与 `M4` 高标 4-Gate 科学闭环（100x 提速 / 删半代码 / Bug 转属性测试 / 隐式不变量证明与反例） |
| **1-Hop 专项手册** | [`项目契约手册.md`](./项目契约手册.md) | `L1/L2/L3` 三级认知契约建档、过时挑战与安全就地刷新、`L1` 冲突升级裁决 |
| **1-Hop 专项手册** | [`UI工程与审美手册.md`](./UI工程与审美手册.md) | 视觉工程、设计系统与 Theme Token（`R2`）边界、触感配方与可选无障碍微交互 |
| **目标项目模板** | [`项目契约模板.md`](./项目契约模板.md)、[`任务交接卡模板.md`](./任务交接卡模板.md) | 复制到目标项目的 `L1/L2/L3` 契约模板，以及 ≤40 行的 `E3` 长程交接卡模板 |
| **目标项目分发包** | [`开设项目时直接拖动/README.md`](./开设项目时直接拖动/README.md) | 自包含打包目录（18 个同步运行文件 + 说明），复制进目标项目即用 |

### 10 支运行时脚本 + 1 支源仓打包脚本（`scripts/`）

| 脚本 | 作用域 | 核心能力 |
| :--- | :--- | :--- |
| [`contract_check.sh`](./scripts/contract_check.sh) | 运行时 | 校验 `L1/L2/L3` 隔离（混入报 `107`）、自动检测 `L2` Git 锚点过时（`108`）、导出保护路径与 `L1` 哈希 |
| [`diff_risk_check.sh`](./scripts/diff_risk_check.sh) | 运行时 | 改后静默扫描 `git diff` 与保护路径，实测风险超过声明档即返回 `Exit 110 (ESCALATE_RISK)` |
| [`capture_baseline.sh`](./scripts/capture_baseline.sh) | 运行时 | 原子写入测试失败签名、基准值、`l1_contract.sha256`、`evidence.sha256` 与 `M4` 锁定 `oracle.sha256` |
| [`watchdog_gate.sh`](./scripts/watchdog_gate.sh) | 运行时 | Layer 1 机械门禁：按 `R0–R3 / M1–M4` 校验回归、基准、篡改、假命令、Flake 隔离并输出四态 `VERDICT` |
| [`fix_attempt.sh`](./scripts/fix_attempt.sh) | 运行时 | 4 轮进展感知熔断：记录 `假设→证据→证伪`，拦截 `201` 震荡、`203` 零信息增益、`204` 补丁膨胀与 `202` 超限 |
| [`init_project_contract.sh`](./scripts/init_project_contract.sh) | 运行时 | 在目标项目生成 `DRAFT` 契约、`.agents/workflow.config`、`.gitignore` 与 `decisions/`、`fitness/` 目录 |
| [`install_codex_workflow.sh`](./scripts/install_codex_workflow.sh) | 运行时 | 字节级安全注入 0-Hop 入口到 `AGENTS.md`/`AGENTS.override.md`（兼容平滑升级旧版接入区块） |
| [`task_card.sh`](./scripts/task_card.sh) | 运行时 | 初始化与校验 ≤40 行的 `E3` 交接卡，支持 `.agents/` 与 `项目工作流/本地交接/` 双路径 |
| [`rollback.sh`](./scripts/rollback.sh) | 运行时 | 先封存 `rescue/head_*` 与 `rescue/wip_*` 再恢复，支持 `--dry-run`、`--list` 与非 Git 目录快照 |
| [`ui_tactile_kit.js`](./scripts/ui_tactile_kit.js) | 运行时 | 可选零外部音频文件的 Web Audio 微交互工具（默认 `'disabled'` 禁音） |
| [`sync_pack.sh`](./scripts/sync_pack.sh) | **仅限源仓** | `--sync` / `--check` 校验根目录 18 个运行文件与 `开设项目时直接拖动/` 零漂移且无旧版残留 |

仓库级专题入口：[`维护与测试/`](./维护与测试/README.md) · [`开源发布与维护/`](./开源发布与维护/README.md) · [`自动化与GitHub配置/`](./自动化与GitHub配置/README.md) · [`调研与设计依据/`](./调研与设计依据/README.md)

---

## 仓库自检与边界

修改本仓库后，在仓库根目录跑完这 6 项全量隔离检查（需要 Bash、Git、Perl 与检查可选 UI 模块的 Node.js）：

```bash
for s in scripts/*.sh tests/*.sh; do bash -n "$s" || exit; done
node --input-type=module --check < scripts/ui_tactile_kit.js
bash scripts/sync_pack.sh --check
bash tests/check_markdown_links.sh
bash tests/test_codex_install.sh
bash tests/test_project_aware_workflow.sh
```

**已知能力边界：**
- 这套机制把「改一处崩全局」和「AI 靠叙事蒙混过关」的概率压到很低，但不能替代代表性测试、线上监控与人工复核。
- 正式可信基线与 `L2` 提交锚点过时检测依赖 Git；纯文件夹会降级为目录快照和本地交接卡，裁决最高为 `PARTIAL`。
- 全部脚本目前在类 Unix 环境（macOS / Linux）验证，Windows 原生环境尚未纳入 CI 测试矩阵。
- 复制任何外部开源代码或 UI 片段前，请按现行许可证自行核验兼容性。

---

## 致谢、贡献与许可

- 高标攻坚模式（`M4`）的四个挑战原型源自 Lauren Tan（`@poteto`）的 [X 原帖](https://x.com/poteto/status/2126754224843473374)，任务澄清与外部验证视角吸收了 Cursor [`pstack`](https://github.com/cursor/plugins/blob/main/pstack/docs/guide/02-poteto-mode.md)（`/reframe`、`/sharpen`）的公开设计。
- 欢迎提可复现 Issue 或 PR，规范见 [`CONTRIBUTING.md`](./CONTRIBUTING.md)；安全问题请按 [`SECURITY.md`](./SECURITY.md) 私下报告；发布边界与版本历史见 [`OPEN_SOURCE_PLAN.md`](./OPEN_SOURCE_PLAN.md) 与 [`CHANGELOG.md`](./CHANGELOG.md)。本项目基于 [MIT License](./LICENSE) 开源。
