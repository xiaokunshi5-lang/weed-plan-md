# 开设项目时直接拖动

这个目录是一套**开箱即用、可整包复制**的工作流包。开新项目时，把里面的所有文件和子目录一起拖进目标项目即可，日常只需要按下面几步走：

1. **先读底线**：让 Agent 先读 [`核心守则.md`](./核心守则.md)（42 行常驻红线：含统一 `S / M / L` 分级、先复述需求再改码的对齐规则，以及防作弊/防失控门禁）。
2. **初始化并确认契约**：
   - 第一次接入先跑 [`scripts/init_project_contract.sh`](./scripts/init_project_contract.sh)，它会在目标项目生成 `.agents/PROJECT_CONTRACT.md`（`DRAFT`）和本地配置骨架（不覆盖已有文件）。
   - 让 Agent 按[`项目适配与契约初始化工作流.md`](./项目适配与契约初始化工作流.md)只读扫仓填表，由你拍板把 `contract_status` 改成 `CONFIRMED` 并把契约纳入项目 Git。之后日常任务直接读契约，不再加载初始化手册。
3. **填好命令并锁基线**：把真实测试、核心回归、冒烟、静态检查和性能命令填进 `.agents/workflow.config`（禁用 `true` / `exit 0` 占位），在稳定提交上执行 `scripts/capture_baseline.sh <stable-tag-or-commit>`。
4. **按任务挑主流程 + 按需翻手册**：
   - 新功能 / 重构 → [`计划工作流.md`](./计划工作流.md)
   - 修 Bug / 性能退步 → [`程序修复工作流.md`](./程序修复工作流.md)
   - 契约启用了前端规则时 → [`UI审美与开源组件借鉴工作流.md`](./UI审美与开源组件借鉴工作流.md)
   - `M / L 级`或超过 3 轮的长任务，配合 [`scripts/task_card.sh`](./scripts/task_card.sh) 与 [`任务交接卡模板.md`](./任务交接卡模板.md) 维护 `.agents/TASK_CARD.md`。
   - 遇到外部引包、看门狗熔断或写触感 CSS 时，再分别翻 [`references/`](./references/) 里的对应手册。

## 目录内容

| 路径 | 作用 |
| :--- | :--- |
| [`核心守则.md`](./核心守则.md) | 常驻底线：先对齐再改码、跨任务红线与 `S / M / L` 分级 |
| [`项目契约模板.md`](./项目契约模板.md) | 项目契约模板：初始化后落盘为 `.agents/PROJECT_CONTRACT.md` |
| [`项目适配与契约初始化工作流.md`](./项目适配与契约初始化工作流.md) | 仅在建档、`DRAFT` 或修订契约时加载的扫仓与确认指南 |
| [`任务交接卡模板.md`](./任务交接卡模板.md) | 长任务持续状态交接卡模板（运行态写入 `.agents/TASK_CARD.md`） |
| [`计划工作流.md`](./计划工作流.md) | 主流程：新功能、重构、架构演进 |
| [`程序修复工作流.md`](./程序修复工作流.md) | 主流程：缺陷修复、性能退步、效果纠偏 |
| [`UI审美与开源组件借鉴工作流.md`](./UI审美与开源组件借鉴工作流.md) | 主流程：按契约裁剪的前端交互与动效规则 |
| [`references/oss_dependency_guard.md`](./references/oss_dependency_guard.md) | 按需手册：外部依赖安全、许可证核验与溯源规范 |
| [`references/watchdog_and_recovery.md`](./references/watchdog_and_recovery.md) | 按需手册：看门狗独立裁决、熔断与恢复指引 |
| [`references/ui_css_arsenal.md`](./references/ui_css_arsenal.md) | 按需手册：触感反馈 CSS 样板与无障碍降级参考 |
| [`工作流完善调研与实施计划.md`](./工作流完善调研与实施计划.md) | 历史调研记录；日常开工不用打开，保留供追溯 |
| [`scripts/init_project_contract.sh`](./scripts/init_project_contract.sh) | 创建 `DRAFT` 契约与 `.agents/workflow.config` 骨架 |
| [`scripts/capture_baseline.sh`](./scripts/capture_baseline.sh) | 在稳定 Git 引用上原子捕获可信基线 |
| [`scripts/task_card.sh`](./scripts/task_card.sh) | 初始化并校验 `.agents/TASK_CARD.md` 交接卡 |
| [`scripts/watchdog_gate.sh`](./scripts/watchdog_gate.sh) | 校验契约、基线、新增失败、核心路径、范围、性能与静态检查 |
| [`scripts/fix_attempt.sh`](./scripts/fix_attempt.sh) | 记录单根因修复尝试，拦截重复假设与代码震荡 |
| [`scripts/rollback.sh`](./scripts/rollback.sh) | 创建救援分支并回滚，或处理非 Git 目录快照 |
| [`scripts/sync_pack.sh`](./scripts/sync_pack.sh) | 在源仓库中同步根目录与本目录 21 个镜像文件并校验一致性 |
| [`scripts/ui_tactile_kit.js`](./scripts/ui_tactile_kit.js) | 可选 Web Audio 反馈组件（默认禁音） |
| [`tests/`](./tests/) | 工作流包自身回归与链接校验（开设项目时可选保留，不参与业务测试） |

## 拖动注意事项

- 请**完整拖入**本目录内全部内容（保留 `核心守则.md`、模板、`references/` 与 `scripts/`），不要只拆走一两个 Markdown 文件，否则文档相对链接和门禁脚本会找不到依赖。
- 脚本会执行 `.agents/workflow.config` 里的命令并操作 Git 分支/标签/回滚，首次使用请在副本里试跑，并用 `--dry-run` 预演回滚。
- 源仓库中通过 [`scripts/sync_pack.sh`](./scripts/sync_pack.sh) 保持本目录 21 个运行与测试文件与根目录逐字节同步。
