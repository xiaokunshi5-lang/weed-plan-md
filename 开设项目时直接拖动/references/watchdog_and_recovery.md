# 看门狗审查、退出码与熔断恢复手册

> **按需加载**：仅在执行看门狗终审、记录 `PARTIAL` 豁免 ADR、处理断路器熔断（`202/203`）或排查疑难复现时加载。底线规范见 `核心守则.md`，门禁入口为 `scripts/watchdog_gate.sh`。

## 1. 独立看门狗净室语义审查清单

独立审查者或子代理仅接收净变更（`git diff <base> HEAD`）、复现靶标/期望与 `.agents/PROJECT_CONTRACT.md`，不读长篇自辩过程。在 `scripts/watchdog_gate.sh` 通过的基础上重点核查：

1. **硬编码特判骗绿灯**：源码是否针对测试输入写死分支（如 `if x == test_val`）或返回常量掩盖未实现逻辑。
2. **静默违背项目契约**：是否破坏 `.agents/PROJECT_CONTRACT.md` 第 4 章有意设计或第 5 章保护边界。
3. **越界混入顺手重构**：是否包含超出 `.agents/TASK_CARD.md` 范围的无关重构、格式化或越界修改。
4. **复现覆盖真实根因**：`tests/test_repro_<id>.*` 是否真实覆盖根因路径而非表面症状，且无弱断言或假成功分支。

审查建议按待验证假设输出：阻断缺陷（`Blocker`/`Major`）打回并计入试错次数；仅措辞或次要风格的 `Minor` 不阻断出厂且不计入熔断。

## 2. 自动化门禁退出码速查表

| 退出码 | 脚本 | 触发原因与处置 |
| :--- | :--- | :--- |
| `0` | `watchdog_gate.sh` | `PASS`（已验证项全绿），或用户显式设置 `ALLOW_UNVERIFIED=1` 豁免缺项时的 `PARTIAL` |
| `101` | `watchdog_gate.sh` | 目标复现 / 新增 AC 失败（并发或偶发缺陷可用 `REPRO_REPEAT=3` 连跑 3 次验证） |
| `102` | `watchdog_gate.sh` | 全量测试出现相对可信基线的新增失败 |
| `103` | `watchdog_gate.sh` | 性能劣化超阈值，或 `PERF_CRITICAL=1` 时缺 `BENCH_CMD` / 数值基准 |
| `104` | `watchdog_gate.sh` | 防作弊或证据篡改审计失败（改删既有测试、篡改契约/基线/配置，或注入 `.skip`/`xfail`/`.only`/`exit(0)`） |
| `105` | `watchdog_gate.sh` | 静态语法或类型检查（`LINT_CMD`）未通过 |
| `106` | `watchdog_gate.sh` | 契约未确认/含占位符、命令或阈值变更未重采基线、假命令（`true`/`:`/`exit 0`）拦截、未豁免缺项，或 `REQUIRE_WAIVER_ADR=1` 缺 ADR |
| `107` | `watchdog_gate.sh` | 基线本身不稳定（存在未登记失败签名，或核心/冒烟/静态基线真实失败） |
| `108` | `watchdog_gate.sh` | 核心链路（`CORE_REGRESSION_CMD`）或端到端冒烟（`SMOKE_CMD`）回归失败 |
| `109` | `watchdog_gate.sh` | 变更超出 `MAX_DIFF_FILES` 上限或越出 `ALLOWED_PATHS` 允许前缀 |
| `200–203` | `fix_attempt.sh` | `200` 契约/基线异常；`201` 代码震荡或空改动；`202` 连续试错超 2 次熔断；`203` 重复已证伪假设 |

## 3. `PARTIAL` 豁免 ADR 极简模板

存在未验证项且用户明确接受风险并设置 `ALLOW_UNVERIFIED=1` 时，写入 `.agents/decisions/ADR-<id>.md`（开启 `REQUIRE_WAIVER_ADR=1` 时缺少 ADR 会触发 Exit `106`）：

```markdown
# ADR-<id>: <未验证检查项豁免说明>
- **背景**：当前环境或发布窗口无法运行该检查的原因
- **未验证项**：缺失的具体门禁项（如 `BENCH_CMD` / `SMOKE_CMD`）
- **风险影响**：未验证可能遗漏的回归或性能退化影响
- **批准人**：<用户确认人>（<YYYY-MM-DD>）
- **补齐条件**：在何种环境、里程碑或节点前补齐验证并撤销豁免
```

## 4. 断路器熔断（`202/203`）恢复与第二意见流程

1. **停机并记录黑名单**：立即停止继续修改代码，更新 `.agents/TASK_CARD.md` 第 3–4 节（如有 `.agents/HANDOFF.md` 同步记录），将已证伪假设写入排除清单。
2. **统一安全回退**：如需回退工作区，统一调用 `scripts/rollback.sh <tag> [--dry-run]`（自动将当前 `HEAD` 与未提交改动保存至 `rescue/*` 分支），严禁裸跑 `git reset --hard`。
3. **开启第二意见重审**：仅在用户授权 `ALLOW_SECOND_OPINION=1` 后，切换全新干净上下文，基于失败日志、`.agents/TASK_CARD.md` 与契约从非黑名单方向切入；若仍失败则停止修补，呈交架构级权衡转入 `计划工作流.md`。

## 5. 疑难缺陷最小复现与 `git bisect` 速查

复现脚本统一命名 `tests/test_repro_<id>.*`：单文件独立运行、使用标准断言（修前稳定 `Exit != 0`，修后稳定 `Exit == 0`）、聚焦根因；并发缺陷配合 `REPRO_REPEAT=3` 验证，修复后保留入回归套件。

```bash
# 二分定位首个引入缺陷的 Commit（<good-tag> 为已知正常版本，定位后执行 git bisect reset 退出）
git bisect start HEAD <good-tag> && git bisect run pytest tests/test_repro_<id>.py
git bisect reset
```
