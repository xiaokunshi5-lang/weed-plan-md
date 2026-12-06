# WEED PLAN.MD Open Source Plan

> Originally launched at `v0.1.0` · Repository: `xiaokunshi5-lang/weed-plan-md`

## Purpose

Publish a reusable workflow pack that helps an AI coding agent align intent, respect project constraints, scale ceremony to real risk, and prove changes with objective evidence rather than narrative claims.

## What is published

- **Flat 1-Hop v2 workflow pack**: entry `README.md`, `核心守则.md` (0-Hop always-on kernel, `<=100` lines), four flat 1-Hop playbooks (`工程交付手册.md`, `高标攻坚手册.md`, `项目契约手册.md`, `UI工程与审美手册.md`), two templates (`项目契约模板.md`, `任务交接卡模板.md`), and `本地交接/.gitignore`.
- **Deterministic scripts & self-tests**: runtime gates and helpers (`contract_check.sh`, `diff_risk_check.sh`, `capture_baseline.sh`, `watchdog_gate.sh`, `fix_attempt.sh`, `init_project_contract.sh`, `install_codex_workflow.sh`, `task_card.sh`, `rollback.sh`, `ui_tactile_kit.js`), repository sync checker (`sync_pack.sh`), and isolated test suites under `tests/`.
- **Self-contained starter pack**: `开设项目时直接拖动/` (18 synced runtime files plus `README.md`), maintained via `scripts/sync_pack.sh` and copied into consuming projects as `项目工作流/`.
- **Public-repository files**: MIT license, Agent instructions, contribution guide, security policy, changelog, release plan, classification index, CI, Issue template, and `.gitignore`.

Only the current workflow pack is published. Local archives, private projects, `.agents/` state, generated baselines, snapshots, local handoff cards, credentials, and absolute workstation paths are excluded.

## How to explain the design

The v2 pack separates four concerns cleanly:

1. **Global 0-Hop / 1-Hop process**: risk (`R0–R3`) decoupled from effort (`E1–E3`) with post-edit mechanical escalation (`diff_risk_check.sh`), four explicit change modes (`M1–M4`), a progress-aware circuit breaker, and two-layer watchdog verification (`Layer 1` deterministic scripts + `Layer 2` clean-room adversarial verification on `R2/R3/M4`).
2. **Epistemic project contract**: `L1` user-normative invariants (hash-locked), `L2` code/test-observed facts (Git-anchor staleness detection with safe in-place refresh), and `L3` physically isolated AI hypotheses (never a hard gate).
3. **Grounded high-ambition mode (`M4`)**: four-gate scientific loop (feasibility bound -> locked external `oracle.sha256` -> sandboxed exploration -> proof-carrying delivery) for 100x optimization, safe dead-code deletion, bug-to-property testing, and invariant mining.
4. **Honest four-state evidence**: `PASS | PARTIAL | FAIL | WAIVED`, where missing checks, non-Git directories, or quarantined flakes yield `PARTIAL`, never `PASS`.

Examples such as real-time interpretation, games, and expressive frontends illustrate different quality orderings. They are not hardcoded categories. A review suggestion may be accepted, rejected, or deferred only with evidence.

## Release policy

- Keep global playbooks and templates domain-neutral, concise, and strictly within the flat 1-Hop topology.
- Require Shell/JS syntax checks, pack sync verification (`bash scripts/sync_pack.sh --check`), Markdown local link checks, `bash tests/test_codex_install.sh`, `bash tests/test_project_aware_workflow.sh`, and a clean-clone check before a release.
- Do not require users to upload project source. Local evidence configuration, generated baselines, and handoff cards remain outside this repository.
- Prefer new commits for post-publication corrections; do not rewrite public history.
- Reproducibility and truthful `PASS | PARTIAL | FAIL | WAIVED` semantics take priority over adding extra workflow ceremony.

## Verification and rollback boundaries

CI runs on Ubuntu with standard Bash, Git, Perl, and Node.js and uses no repository secrets. Releases are created only after CI succeeds.

The runtime scripts execute local commands configured in `.agents/workflow.config` and may create rescue branches, Git tags, commits (only when explicitly requested via `--commit`), or directory snapshots. Rollback workflows require a `--dry-run` preview and explicit user confirmation before destructive reset. Users remain responsible for reviewing local configuration and keeping independent backups.
