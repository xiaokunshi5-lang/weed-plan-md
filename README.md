# WEED PLAN.MD

**English:** A lean Markdown workflow pack that aligns AI coding agents on project intent, constraints, and verification evidence before they touch code.

假设一次代码审查给稳定运行的同声传译项目挑出十处“不规范”：缓存、轮询、宽泛异常、兼容分支全在名单里。AI 照着改完，代码看起来确实清爽不少，可首字时延和断流恢复可能一起退化——**单看每一刀都“符合最佳实践”，合起来却刚好砍在项目最不能丢的那两件事上。**

**WEED PLAN.MD** 专治这种「局部正确、全局改坏」。它不是框架，也不是侵入业务的 CLI 工具，而是一组写给 Coding Agent 看的 Markdown 工作流和几支轻量本地脚本。核心只抓三件事：**动手前先复述对齐、改代码看项目契约、交差时拿基线和证据说话。**

先看：[四层轻量设计](#为什么把规则拆成四层) · [跑起来什么样](#一次改动怎么落地) · [三分钟上手](#三分钟上手) · [目录索引](#目录里有什么) · [全部入口](./分类总览.md)

> [!TIP]
> 开新项目最省事的用法：直接把 [`开设项目时直接拖动/`](./开设项目时直接拖动/README.md) 里的全部文件拖进你的项目根目录。

---

## 为什么把规则拆成四层

把所有规矩塞进一份八百行的超级 Prompt，结果往往两头不讨好：聊过几轮后 AI 就把开头的红线忘了；改个两行小 Bug，还得陪它走一遍大工程仪式。

所以我们把规则拆成“常驻只留底线、其余按需打开”的四层结构：

1. **常驻底线只有 42 行（[`核心守则.md`](./核心守则.md)）**：所有任务开头必读。它统一了 `S / M / L` 分级，以及**“先用自己的话复述需求，再改代码”**的对齐机制：
   - **小且明确（`S 级`：`<=2` 文件、`<=50` 行且不碰核心链路）**：AI 用 `<=3` 行复述理解后直接干活，不做多余追问；
   - **需求含糊或改动较大（`M / L 级`）**：先辨析容易歧义的专业术语，复述「要做什么 / 不做什么 / 怎么算做完」，再用专家视角补全边界探针和回归检查——**但绝不替你扩大需求范围，也不越权做架构或产品取舍。**
2. **项目契约（[`项目契约模板.md`](./项目契约模板.md) → `.agents/PROJECT_CONTRACT.md`）**：AI 只读扫仓起草，由你拍板确认。里面写清项目 `P1 > P2 > P3` 谁排第一、哪些反直觉代码是故意这样写的、哪些行为绝对不能破。日常开工直接读契约；只有新建或修订契约时才打开[`项目适配与契约初始化工作流.md`](./项目适配与契约初始化工作流.md)。
3. **长任务交接卡（[`任务交接卡模板.md`](./任务交接卡模板.md) + [`task_card.sh`](./scripts/task_card.sh) → `.agents/TASK_CARD.md`）**：`M / L 级`或超过 3 轮的对话，每轮开头刷新一次当前目标、边界、已排除假设和下一步，不再指望 AI 从上万字聊天记录里自己回忆。
4. **单选主流程 + 按需手册（`references/`）**：按任务单选[`计划工作流.md`](./计划工作流.md)或[`程序修复工作流.md`](./程序修复工作流.md)，只有契约启用了前端规则才读[`UI审美与开源组件借鉴工作流.md`](./UI审美与开源组件借鉴工作流.md)；依赖许可、看门狗恢复、UI CSS 样板全放在 `references/` 里，不占日常上下文。

---

## 一次改动怎么落地

| 阶段 | 在干什么 | 留下的东西 / 谁拍板 |
| :--- | :--- | :--- |
| **1. 读契约并对齐** | 读[`核心守则.md`](./核心守则.md)和项目契约；按 `S / M / L` 复述理解、澄清术语 | 关键歧义与 `P1–P3` 取舍由用户拍板 |
| **2. 锁定可信基线** | [`capture_baseline.sh`](./scripts/capture_baseline.sh) 在稳定提交上记录测试失败签名与性能数值 | `.agents/baseline/`（先写暂存再替换，失败不毁旧基线） |
| **3. 最小切片与熔断** | 先写失败复现或 AC 断言再改代码；[`fix_attempt.sh`](./scripts/fix_attempt.sh) 记录假设，连败 2 次或代码震荡即用 [`rollback.sh`](./scripts/rollback.sh) 退回 | 救援分支保留现场，不裸跑破坏性回滚 |
| **4. 独立看门狗门禁** | 独立上下文跑 [`watchdog_gate.sh`](./scripts/watchdog_gate.sh)，查契约/基线篡改、新增失败、核心路径、性能、Diff 范围与空命令 | 审查工具和看门狗意见只是待验证假设，逐条裁决 `采纳 / 拒绝 / 暂缓` |
| **5. 四栏诚实交付** | 按**已修复 / 保持不变 / 尚未验证 / 已拒绝建议及理由**汇报；长期设计理由回写契约或 ADR | 缺项留在「尚未验证」；仅在用户记录 ADR 并传 `ALLOW_UNVERIFIED=1` 时报 `PARTIAL`，绝不冒充 `PASS` |

**举个实际的裁决例子：** 静态审查建议“把实时链路里的轮询改成同步等待，少一段状态管理”。这套流程不会让 AI 盲从“更干净的写法”，而是先过契约裁决表：

| 审查建议 | 裁决结论 | 必须拿出的证据 |
| :--- | :--- | :--- |
| 把轮询改成同步等待 | 默认 `拒绝` 或 `暂缓` | 对照契约 P1，提供首字时延和断流恢复的实测对照 |
| 把宽泛异常捕获收窄 | 仅当复现测试变绿且不破契约时才 `采纳` | 失败签名定位、核心回归零新增失败、静态检查结果 |

**“这样写更规范”本身不是理由；能证明没伤到项目首要目标才是。**

---

## 三分钟上手

先在副本里跑通自检（需要 Bash、Git，以及检查可选 UI 脚本用的 Node.js）：

```bash
git clone https://github.com/xiaokunshi5-lang/weed-plan-md.git
cd weed-plan-md
bash tests/test_project_aware_workflow.sh
```

把工作流接入你的目标项目（也可直接拖入 [`开设项目时直接拖动/`](./开设项目时直接拖动/README.md)）：

```bash
cd /path/to/your-project
WORKFLOW_PACK="/path/to/weed-plan-md"
"${WORKFLOW_PACK}/scripts/init_project_contract.sh"
```

接下来按这四步走：

1. **填契约并确认**：让 Agent 按[`项目适配与契约初始化工作流.md`](./项目适配与契约初始化工作流.md)只读扫仓，填完 `.agents/PROJECT_CONTRACT.md` 第 1–8 章并清空所有 `{{...}}`。你确认后把 `contract_status` 改成 `CONFIRMED`（**契约、`.agents/decisions/` 与 `.agents/fitness/` 纳入 Git**；过程配置与交接卡由 `.agents/.gitignore` 自动留本地）。
2. **填真实证据命令**：把测试、核心回归、冒烟、静态检查和性能命令填进 `.agents/workflow.config`。别写 `true` 或 `exit 0` 占位，脚本会直接打回；`BENCH_CMD` 最后一行必须输出单个数值。
3. **捕获稳定基线**：在用户认可的稳定提交或标签上跑一次基线锁定：
   ```bash
   "${WORKFLOW_PACK}/scripts/capture_baseline.sh" <stable-tag-or-commit>
   ```
4. **日常开工**：每次任务先读[`核心守则.md`](./核心守则.md)和 `.agents/PROJECT_CONTRACT.md`，再按需求选一份主流程：新功能/重构读[`计划工作流.md`](./计划工作流.md)，修 Bug/性能退步读[`程序修复工作流.md`](./程序修复工作流.md)，契约启用了前端规则才读[`UI审美与开源组件借鉴工作流.md`](./UI审美与开源组件借鉴工作流.md)。

> [!NOTE]
> 脚本会通过 `bash -c` 执行你在 `.agents/workflow.config` 里填写的本地命令，部分脚本会创建 Git 标签、救援分支或回滚工作区。第一次使用请先看一遍脚本、留好备份，并用 `--dry-run` 预演回滚。

---

## 目录里有什么

维护、CI 与历史调研入口统一收在[`分类总览.md`](./分类总览.md)；日常运行和拖入新项目核心用到的文件就下面这些：

| 用途 | 文档 / 手册 | 对应脚本 |
| :--- | :--- | :--- |
| **全局底线与对齐规则（必读）** | [`核心守则.md`](./核心守则.md) | — |
| **首次接入与项目契约** | [`项目适配与契约初始化工作流.md`](./项目适配与契约初始化工作流.md)、[`项目契约模板.md`](./项目契约模板.md) | [`init_project_contract.sh`](./scripts/init_project_contract.sh)、[`capture_baseline.sh`](./scripts/capture_baseline.sh) |
| **长任务持续交接卡** | [`任务交接卡模板.md`](./任务交接卡模板.md) | [`task_card.sh`](./scripts/task_card.sh) |
| **新功能、重构与交付** | [`计划工作流.md`](./计划工作流.md) | [`watchdog_gate.sh`](./scripts/watchdog_gate.sh) |
| **缺陷排查、回滚与纠偏** | [`程序修复工作流.md`](./程序修复工作流.md) | [`fix_attempt.sh`](./scripts/fix_attempt.sh)、[`rollback.sh`](./scripts/rollback.sh) |
| **按契约裁剪的前端微交互** | [`UI审美与开源组件借鉴工作流.md`](./UI审美与开源组件借鉴工作流.md) | [`ui_tactile_kit.js`](./scripts/ui_tactile_kit.js)（默认禁音） |
| **按需参考手册** | [`oss_dependency_guard.md`](./references/oss_dependency_guard.md)、[`watchdog_and_recovery.md`](./references/watchdog_and_recovery.md)、[`ui_css_arsenal.md`](./references/ui_css_arsenal.md) | [`sync_pack.sh`](./scripts/sync_pack.sh)（同步 21 个镜像文件） |
| **设计依据与发布边界** | [`工作流完善调研与实施计划.md`](./工作流完善调研与实施计划.md)、[`OPEN_SOURCE_PLAN.md`](./OPEN_SOURCE_PLAN.md) | [`test_project_aware_workflow.sh`](./tests/test_project_aware_workflow.sh) |

---

## 仓库自检与能力边界

改动本仓库本身后，在根目录跑齐这五条命令即可：

```bash
bash -n scripts/*.sh tests/*.sh
node --input-type=module --check < scripts/ui_tactile_kit.js
bash scripts/sync_pack.sh --check
bash tests/check_markdown_links.sh
bash tests/test_project_aware_workflow.sh
```

[`tests/test_project_aware_workflow.sh`](./tests/test_project_aware_workflow.sh) 内含 **57 项**隔离回归断言，全部在临时目录创建独立 Git / 非 Git 沙盒运行，不会碰你的业务工作区。

**能力边界：**
- 这套流程能显著压低「局部正确、全局破坏」的概率，但不能替代代表性测试、线上监控和人工复核。
- 正式可信基线依赖 Git；非 Git 目录只支持快照回滚，不构成可信基线。
- 全部脚本目前在类 Unix 环境（macOS / Linux）验证，Windows 原生环境尚未纳入测试矩阵。
- 仓库里提到的外部开源项目或组件片段仅作参考，复制进你自己的项目前请逐项核验当前许可证。

---

## 贡献、安全与许可

欢迎提可复现的 Bug、文档歧义或测试缺口，规范见 [`CONTRIBUTING.md`](./CONTRIBUTING.md)。安全或隐私问题请按 [`SECURITY.md`](./SECURITY.md) 私下报告。本仓库以 [MIT License](./LICENSE) 开源。
