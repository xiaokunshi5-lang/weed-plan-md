# Contributing to WEED PLAN.MD

WEED PLAN.MD is a documentation-first v2 workflow pack (a single `<=100`-line 0-Hop kernel plus four flat 1-Hop playbooks) paired with deterministic gate scripts. A good change clarifies engineering intent, tightens objective verification without adding unnecessary `R0` ceremony, or removes ambiguity while staying domain-neutral.

## Before proposing a change

1. Read [`README.md`](./README.md), [`核心守则.md`](./核心守则.md), and the playbook or script affected by your change.
2. Open or find a GitHub Issue that describes a reproducible failure, a misleading rule, or a concrete adoption problem.
3. Keep one pull request focused on one behavior. Preserve the flat 1-Hop topology (do not reintroduce multi-hop reference subdirectories) and each document's line budget.
4. If you change a script, add or update an isolated assertion in [`tests/`](./tests/).
5. If you add or rename a document, update [`README.md`](./README.md) and [`分类总览.md`](./分类总览.md) and verify local links.
6. If you copy code, CSS, or media from another source, verify its current SPDX license and preserve required notices.

## Local verification

```bash
for s in scripts/*.sh tests/*.sh; do bash -n "$s" || exit; done
node --input-type=module --check < scripts/ui_tactile_kit.js
bash scripts/sync_pack.sh --check
bash tests/check_markdown_links.sh
bash tests/test_codex_install.sh
bash tests/test_project_aware_workflow.sh
```

Tests must create their own temporary fixtures and must not modify a contributor's project files. If you modify any of the 18 mirrored runtime files, run `bash scripts/sync_pack.sh --sync` before committing.

## Pull request checklist

- [ ] The proposal explains which project context, risk boundary, or evidence problem it solves.
- [ ] Global playbooks and templates remain domain-neutral and within the flat 1-Hop topology.
- [ ] Four-state verdict (`PASS | PARTIAL | FAIL | WAIVED`), `L1/L2/L3` epistemic isolation, `DRAFT/CONFIRMED`, and `--dry-run` rollback semantics remain intact.
- [ ] `bash scripts/sync_pack.sh --check`, all local checks, and changed links pass.
- [ ] `CHANGELOG.md` is updated for user-visible changes.
- [ ] No credentials, local paths, private project files, local handoff artifacts, or generated baselines are included.

Issues and pull requests are expected to stay civil and specific. Maintainers may ask for a minimal reproduction or defer changes that broaden the project's scope without evidence.
