# 维护与测试

这里收录的是「检查工作流本身是否还可靠」的入口，不是开项目时必须拖走的业务流程。

- [`../tests/test_project_aware_workflow.sh`](../tests/test_project_aware_workflow.sh)：端到端隔离回归测试，覆盖 `R0` 零仪式与 `diff_risk_check.sh` 越界升级（`Exit 110`）、`L1/L2/L3` 三级认知契约与过时检测（`Exit 107/108`）、`watchdog_gate.sh` 四态裁决（`PASS | PARTIAL | FAIL | WAIVED`）、严格 Flake 隔离、`M4` 锁定 `oracle.sha256` 防篡改、假命令拦截、4 轮进展感知熔断（`Exit 201–204`）、`E3` 交接卡校验与非 Git 回退。
- [`../tests/test_codex_install.sh`](../tests/test_codex_install.sh)：隔离验证 Codex 安装器、旧版 v1 区块向 `核心守则.md` 0-Hop 入口的平滑迁移、`AGENTS.override.md` 优先级、CRLF/字节保留与目录隔离。
- [`../scripts/sync_pack.sh`](../scripts/sync_pack.sh)：校验根目录 18 个运行文件与 [`../开设项目时直接拖动/`](../开设项目时直接拖动/README.md) 分发包零漂移且无旧版残留。
- [`../tests/check_markdown_links.sh`](../tests/check_markdown_links.sh)：检查仓库内所有 Markdown 文件本地链接有效性及围栏代码块配对。
- [`../scripts/ui_tactile_kit.js`](../scripts/ui_tactile_kit.js)：可选 UI 触感音效组件，按 ES Module 进行语法校验。

在工作流仓库根目录运行全部 6 项检查：

```bash
for s in scripts/*.sh tests/*.sh; do bash -n "$s" || exit; done
node --input-type=module --check < scripts/ui_tactile_kit.js
bash scripts/sync_pack.sh --check
bash tests/check_markdown_links.sh
bash tests/test_codex_install.sh
bash tests/test_project_aware_workflow.sh
```

回归测试只在临时目录创建隔离的 Git / 非 Git 项目，不会修改当前工作区中的业务文件。改动脚本、契约模板或门禁语义时，应同步补充对应测试断言。
