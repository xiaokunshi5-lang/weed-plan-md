# Changelog

All notable changes to WEED PLAN.MD are documented here. This project uses semantic versioning for its public releases.

## [Unreleased]

### Removed

- Removed the standalone workflow research/implementation plan from the repository and starter pack; updated indexes and the starter-pack allowlist.

### Changed

- Refactored the workflow pack into a four-layer single-authority, progressive-disclosure architecture (`核心守则.md`, `.agents/PROJECT_CONTRACT.md`, `.agents/TASK_CARD.md`, and streamlined main workflows), significantly reducing always-loaded startup context.
- Integrated risk-tiered task kickoff restatement, domain-terminology disambiguation, expert "go deeper, not wider" specification completion, user decision-authority boundaries, and unified global `S/M/L` tiering rules.
- Expanded the isolated regression suite in `tests/test_project_aware_workflow.sh` to 57 assertions.
- Rewrote `README.md` and `开设项目时直接拖动/README.md` for clarity, and aligned `OPEN_SOURCE_PLAN.md`, `CONTRIBUTING.md`, and `AGENTS.md` with the four-layer workflow pack and `sync_pack.sh` check.

### Added

- `核心守则.md` (Layer 1 always-on baseline rules), `任务交接卡模板.md` (Layer 3 task handoff card template), and three on-demand reference manuals under `references/` (`oss_dependency_guard.md`, `watchdog_and_recovery.md`, `ui_css_arsenal.md`).
- `scripts/task_card.sh` to initialize and validate `.agents/TASK_CARD.md` for `M`/`L` and multi-turn tasks.
- `scripts/sync_pack.sh` (`--sync` / `--check`) for explicit allowlist mirroring to `开设项目时直接拖动/` and zero-drift enforcement across all 20 mirrored files.
- `scripts/watchdog_gate.sh` guardrails: no-op dummy-command rejection (`true`, `:`, `exit 0`), `REPRO_REPEAT` repeated reproduction checks, `MAX_DIFF_FILES` / `ALLOWED_PATHS` diff scope gates, and strict waiver enforcement via `REQUIRE_WAIVER_ADR=1`.
- A purpose-based classification map with a self-contained drag-and-drop pack for starting a new project.
- Separate entry points for maintenance tests, open-source governance, research records, and GitHub automation.

### Fixed

- Fixed `scripts/capture_baseline.sh` ignoring custom `TEST_DIR` during test-runner auto-detection and rejected no-op dummy commands (`true`, `:`, `exit 0`).
- Resolved conflicting animation duration, parameter, and muted-audio examples in `UI审美与开源组件借鉴工作流.md` (aligning header metadata in `scripts/ui_tactile_kit.js` to `v1.1`).
- Fixed the `capture_baseline.sh` argument quoting bug in `README.md`.
- Markdown link checks now resolve local links relative to the document that contains them.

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
