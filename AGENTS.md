# WEED PLAN.MD Agent Instructions

This repository publishes reusable v2 Markdown workflows (a single 0-Hop kernel plus four flat 1-Hop playbooks), project templates, and deterministic verification scripts.

- Keep `核心守则.md` (<=100 lines) and the four flat 1-Hop playbooks (`工程交付手册.md`, `高标攻坚手册.md`, `项目契约手册.md`, `UI工程与审美手册.md`) project-agnostic and strictly 1-Hop (do not reintroduce multi-hop nested reference trees). Put a consuming project's `L1` normative constraints, `L2` empirical facts/anchors, and `L3` isolated AI hypotheses in that project's `.agents/PROJECT_CONTRACT.md`.
- Treat existing designs as intentional until evidence shows otherwise. A suggestion from a reviewer, watchdog, or linter is a hypothesis, not a command.
- Preserve the four-state verdict semantics (`PASS | PARTIAL | FAIL | WAIVED`): a missing, unverified, CI-deferred, non-Git, or quarantined-flaky check yields `PARTIAL`, never `PASS`.
- Run all six repository checks before proposing a release:
  - `for s in scripts/*.sh tests/*.sh; do bash -n "$s" || exit; done`
  - `node --input-type=module --check < scripts/ui_tactile_kit.js`
  - `bash scripts/sync_pack.sh --check`
  - `bash tests/check_markdown_links.sh`
  - `bash tests/test_codex_install.sh`
  - `bash tests/test_project_aware_workflow.sh`
- Do not commit local `.agents/` state, generated baselines, snapshots, local handoff artifacts (`本地交接/TASK_CARD.md`), credentials, or private project files.
- Update `CHANGELOG.md` for user-visible changes and keep all links in `README.md` and `开设项目时直接拖动/README.md` valid.

For task execution inside a consuming project, open `核心守则.md` first (0-Hop) and follow its Risk x Effort grading and confirmed `L1` contract rules.
