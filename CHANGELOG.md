# Changelog

All notable changes to WEED PLAN.MD are documented here. This project uses semantic versioning for its public releases.

## [Unreleased]

### Breaking Changes (v2.0 Clean-Slate Rebuild)

- **Flat 0-Hop + 1-Hop topology**: Replaced the multi-hop v1 workflow tree (`计划工作流.md`, `程序修复工作流.md`, `UI审美与开源组件借鉴工作流.md`, `项目适配与契约初始化工作流.md`, `遇到什么任务就看什么.md`, and `references/*`) with one always-on `<=100`-line kernel (`核心守则.md`), four flat 1-Hop playbooks (`工程交付手册.md`, `高标攻坚手册.md`, `项目契约手册.md`, `UI工程与审美手册.md`), and two templates (`项目契约模板.md`, `任务交接卡模板.md`).
- **Orthogonal Risk (`R0–R3`) × Effort (`E1–E3`) grading**: Separated change size/coordination (`Effort`) from blast radius/reversibility (`Risk`), giving `R0/E1` edits true zero upfront ceremony inside `核心守则.md` while enforcing `final_risk = max(declared, observed)` after editing.
- **Four explicit change modes (`M1–M4`)**: Distinguished `M1` hotfix containment (with mandatory follow-up debt marker), `M2` root-cause fix (causal-chain minimality, blocking unrelated cleanups), `M3` standalone behavior-preserving tech-debt refactoring, and `M4` scientific Moonshot mode.
- **Three-tier epistemic contract (`L1/L2/L3`)**: Split `.agents/PROJECT_CONTRACT.md` into `L1` user-normative invariants (hash-locked via `l1_contract.sha256`), `L2` code/test-observed facts (protected paths, commands, and Git-anchored architecture notes checked for staleness), and `L3` physically isolated AI hypotheses (never hard gates).

### Added

- `scripts/contract_check.sh`: Validates `L1/L2/L3` epistemic isolation (`Exit 107` if `L3`/`ai` leaks into `L1/L2`), detects stale `L2` anchors via `git log <last_verified>..HEAD` (`Exit 108` under `--strict-stale`), exports `L2-PATH-*` + `PROTECTED_PATHS`, and computes `--l1-hash`.
- `scripts/diff_risk_check.sh`: Scans tracked, staged, and untracked changes against size thresholds, built-in critical/token patterns, `L2-PATH-*`, and `ORACLE_PATHS`; returns `Exit 110 (ESCALATE_RISK)` when observed risk exceeds `--declared`, and degrades honestly to `PARTIAL` outside Git.
- `高标攻坚手册.md`: Defines `M3` characterization-guarded refactoring and the `M4` 4-Gate scientific loop (Gate 0 physics/Amdahl feasibility fail-fast -> Gate 1 locked `ORACLE_PATHS`/`oracle.sha256` -> Gate 2 sandboxed exploration -> Gate 3 proof-carrying delivery & switchback) for 100x optimization, safe dead-code deletion, bug-to-property testing, and invariant mining.
- `UI工程与审美手册.md`: Self-contained 1-Hop UI playbook uniting visual hierarchy, Theme Token (`R2`) risk boundaries, tactile CSS patterns, inline SPDX license checks, and opt-in `scripts/ui_tactile_kit.js`.
- `scripts/install_codex_workflow.sh`, `tests/test_codex_install.sh`, and `本地交接/.gitignore`: Byte/CRLF-preserving Codex installer (`AGENTS.override.md` precedence, lockfile, symlink/marker safety, 32 KiB warning, smooth v1-to-v2 entry block migration) plus fallback handoff storage (`项目工作流/本地交接/`).
- `scripts/sync_pack.sh` (`--sync` / `--check`): Enforces zero drift across the 18 synced runtime files in `开设项目时直接拖动/` and strips legacy v1 files during `--sync`.

### Changed

- **Layer 1 & Layer 2 Watchdog (`scripts/watchdog_gate.sh` & playbooks)**: Added `--risk R0|R1|R2|R3`, `--mode M1|M2|M3|M4`, `--repro-cmd`, and `--flake-proof`; enforced the four-state verdict lattice (`PASS | PARTIAL | FAIL | WAIVED`), strict flake quarantine (requires base-commit or non-deterministic proof disjoint from modified symbols and caps verdict at `PARTIAL`), `oracle.sha256` tamper checks (`Exit 104`), dummy-command rejection (`Exit 106`), and Layer 2 clean-room narrative-stripped adversarial verification on `R2/R3/M4`.
- **Progress-aware circuit breaker (`scripts/fix_attempt.sh`)**: Replaced the fixed 2-strike halt with a configurable ceiling (default `MAX_ATTEMPTS=4`) logging `Hypothesis -> Evidence -> Falsified`, tripping early on `A->B->A` oscillation (`Exit 201`), zero information gain (`Exit 203`), speculative diff creep (`Exit 204`), or ceiling reached (`Exit 202`), without auto-committing `--no-verify` WIP commits by default.
- **Baseline & setup scripts (`scripts/capture_baseline.sh`, `scripts/init_project_contract.sh`, `scripts/task_card.sh`)**: Added atomic baseline staging, `l1_contract.sha256`, `ORACLE_PATHS` / `oracle.sha256` locking, `TEST_DIR` auto-detection fixes, `--strict` scoping for `R2/R3/M4`, v2 contract seeding (`HEAD_SHA`, `TODAY`, `PROTECTED_PATHS`, `ORACLE_PATHS`, `MAX_ATTEMPTS`), and `<=40`-line `E3` handoff card validation across `.agents/` and `项目工作流/本地交接/`.
- **Safe rollback & non-Git fallback**: Standardized `--dry-run` preview + user approval prior to destructive rollback and explicit `PARTIAL` degradation in non-Git folders.
- **Pre-action alignment & expert blind-spot hard-stop gate (`核心守则.md` & `工程交付手册.md`)**: Locked a mandatory pre-edit stop on `R2/R3`, `M3/M4`, `E2+`, or multi-requirement (`>=2`) prompts requiring plain-language restatement, a 2–5 item domain-expert blind-spot checklist (hidden assumptions, edge failures, compatibility/downstream risks without scope creep), grading/invariants, and explicit user confirmation before editing code, while keeping single unambiguous `R0` edits zero-ceremony.
- **Docs & CI**: Rewrote `README.md`, `开设项目时直接拖动/README.md`, `分类总览.md`, `AGENTS.md`, `CONTRIBUTING.md`, `OPEN_SOURCE_PLAN.md`, `SECURITY.md`, `.github/ISSUE_TEMPLATE/bug_report.yml`, and directory READMEs; updated `.github/workflows/test.yml` and isolated tests under `tests/`.

### Removed

- Removed superseded multi-hop v1 docs (`计划工作流.md`, `程序修复工作流.md`, `UI审美与开源组件借鉴工作流.md`, `项目适配与契约初始化工作流.md`, `遇到什么任务就看什么.md`, the `references/` subdirectory, and standalone research/implementation plans) from the repository root and starter pack.

### Preserved

- Retained `scripts/rollback.sh` (non-destructive rescue branches `rescue/head_*` / `rescue/wip_*`, asset allowlist protection, non-Git snapshots) and `scripts/ui_tactile_kit.js` (`v1.1`, muted `'disabled'` default).
- Preserved core workflow principles: treating existing design as intentional until proven otherwise, risk-scaled requirement restatement ("deeper, not bigger"), honest `PARTIAL` evidence semantics, and external OSS SPDX / slopsquatting verification.

## [0.1.0] - 2026-11-07

Initial public release.

### Added

- Project-aware bootstrap that creates a `DRAFT` contract, asks one high-impact question at a time, and waits for user confirmation.
- A contract template for first principles, ordered quality goals, core paths, design intent, protected behavior, and evidence commands.
- Trusted Git baseline capture for test failure signatures, core regression, smoke checks, static checks, and performance values.
- Watchdog gate with contract and baseline integrity checks, explicit `PARTIAL` reporting, and review-suggestion adjudication.
- Minimal fix-attempt accounting, rollback tooling, and an optional opt-in Web Audio UI kit.
- Planning, repair, and UI workflows that remain global while consuming a project-specific contract.
- Isolated regression tests, Markdown link checks, and a no-secret GitHub Actions workflow.
- MIT license, contribution guidance, security policy, and public-release documentation.

### Known boundaries

- Trusted baseline evidence requires a Git repository.
- Shell scripts and regression tests are validated on Unix-like systems; Windows is not yet in the test matrix.
- The workflow reduces regression risk but does not guarantee correctness or replace representative tests and human review.
