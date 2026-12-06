# 开源借鉴与外部依赖安全守则

> **按需加载**：仅当计划新增第三方依赖包、引入外部组件/字体/图标，或复制借鉴超过 10 行外部开源代码时加载本手册。新增任何外部依赖必须先获用户批准，严禁顺手加包。

## 1. 五级复用优先级阶梯

引入新逻辑或外部组件前，必须严格按从低成本到高风险的顺序逐级排查：

1. **项目内已有工具/组件**：先全局检索当前仓库既有 `utils`、`common`、`components` 与业务模块，严禁同库重复造轮子。
2. **语言/平台标准库**：标准库或现代 OS/浏览器原生 API（如 Python `functools`/`pathlib`、Web 原生 `<dialog>`/`Intl`/`structuredClone()`）可解决的，严禁手搓或额外引包。
3. **已在锁文件中的现有依赖**：检查 `package-lock.json` / `pnpm-lock.yaml` / `uv.lock` / `Cargo.lock` 等既有依赖是否已提供该能力。
4. **自写 `<=50 行` 零依赖实现**：仅当前 3 级均否定且边界简单可控时编写最小实现；若采用有意简化的权宜方案，可加 `ponytail:` 注释标明容量/演进触发条件。
5. **经用户批准引入成熟外部包**：仅当前 4 级均不可行时，才在用户明确同意后引入合规第三方包或借鉴外部开源代码，且必须通过第 2、3 节全套审查。

## 2. 借鉴方式与 SPDX 许可证兼容矩阵

- **仅汲取思想与架构**：阅读外部项目后用本项目原生技术栈完全独立重写，不复制原源码则不受原许可证传染；建议在注释注明 `Inspired by <repo>`。
- **通过包管理器引入或直接复制/改写源码**：必须对照宿主项目许可证（见 `.agents/PROJECT_CONTRACT.md` 或 `.agents/workflow.config` 中的 `PROJECT_LICENSE`）执行下方矩阵：

| SPDX 许可证分类 | 常见协议 | 适用策略与合规要求 |
| :--- | :--- | :--- |
| **安全可用（宽松协议）** | `MIT` / `Apache-2.0` / `BSD-2-Clause` / `BSD-3-Clause` / `ISC` / `0BSD` | 可引入包或合规借用片段；复制代码须保留原作者 `Copyright` 与许可头，`Apache-2.0` 须保留 `NOTICE` 与修改记录。 |
| **条件使用（弱传染协议）** | `MPL-2.0` / `LGPL-2.1` / `LGPL-3.0` | 仅限作为外部包动态链接或独立文件隔离调用；闭源/商业分发及宽松开源项目严禁直接复制源码混入核心文件，须先核对闭源/分发策略。 |
| **闭源/商业默认禁入** | `GPL-2.0` / `GPL-3.0` / `AGPL-3.0` / `SSPL` / `Commons Clause` / 无 `LICENSE` 仓库 | 闭源商业及宽松协议项目默认禁入：`AGPL-3.0`/`SSPL`/`Commons Clause`（网络/商业限制）与无 `LICENSE` 仓库（默认保留全部权利）一律严禁复制或引入；`GPL-2.0/3.0` 仅限宿主自身明确采用兼容 `GPL` 协议时使用。 |

## 3. 防幻觉包（Slopsquatting）三查准入

大模型可能拼凑不存在的包名引发抢注投毒，严禁未核验直接安装，引入任何新依赖包前必须完成三查：

1. **官方注册表真伪核对**：在 PyPI / npm / crates.io 等官方仓库确认包真实存在，逐字核对包名拼写，排除近期抢注空壳包或近似拼写仿冒包。
2. **维护健康度与高危 CVE 检查**：核验近期维护频率与下载量；安装前后运行 `pip-audit` / `npm audit` / `cargo audit` 或 `osv-scanner`，存在未修复高危 CVE 立即拒绝或回退。
3. **传递依赖体积与构建链兼容**：确认传递依赖体积可控、不与现有构建链/运行时冲突，并强制写入项目 Lockfile 锁定精确版本与哈希，严禁悬浮版本号。

## 4. 借鉴代码溯源注释头标准模板

复制或改写外部合规开源代码时，必须在文件或函数顶部完整保留以下溯源头：

```text
// [BORROWED CODE - AUDITED]
// Source URL   : https://github.com/<owner>/<repo>/blob/<commit-or-tag>/<path>
// Commit/Ver   : <commit-sha-or-release-version>
// License      : <SPDX-License-Identifier, e.g. MIT>
// Copyright    : Copyright (c) <year> <author>
// Modifications: <summary of local edits, or "None (verbatim)">
```
