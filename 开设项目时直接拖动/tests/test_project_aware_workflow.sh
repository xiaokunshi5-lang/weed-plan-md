#!/usr/bin/env bash
# Isolated regression tests for the project-contract and evidence gates.
# All fixtures are created in a temporary directory; the workflow pack is read-only.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
WORKFLOW_PACK=$(dirname "$SCRIPT_DIR")
TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/workflow-gate-test.XXXXXX")
LAST_OUTPUT="${TMP_ROOT}/last-output.log"
trap 'rm -rf "$TMP_ROOT"' EXIT

pass_count=0

expect_status() {
    local expected="$1" label="$2"
    shift 2
    local status=0
    "$@" >"$LAST_OUTPUT" 2>&1 || status=$?
    if [ "$status" -ne "$expected" ]; then
        echo "FAIL: ${label} (expected ${expected}, got ${status})" >&2
        sed 's/^/    /' "$LAST_OUTPUT" >&2
        exit 1
    fi
    pass_count=$((pass_count + 1))
    echo "PASS: ${label}"
}

expect_last_output() {
    local needle="$1" label="$2"
    if ! grep -qF "$needle" "$LAST_OUTPUT"; then
        echo "FAIL: ${label} (missing output: ${needle})" >&2
        sed 's/^/    /' "$LAST_OUTPUT" >&2
        exit 1
    fi
    pass_count=$((pass_count + 1))
    echo "PASS: ${label}"
}

prepare_contract() {
    WORKFLOW_PACK_DIR="$WORKFLOW_PACK" "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
    perl -0pi -e '
        s/contract_status: DRAFT/contract_status: CONFIRMED/;
        s/confirmed_at: ""/confirmed_at: "2026-11-07"/;
        s/confirmed_by: ""/confirmed_by: "automated-test"/;
        s/\{\{[^}]*\}\}/confirmed/g;
    ' .agents/PROJECT_CONTRACT.md
}

setup_project() {
    local root="$1" test_mode="$2" bench_mode="$3" perf_critical="$4"
    local bench_cmd="bash tests/bench.sh"
    mkdir -p "$root"
    cd "$root"
    git init -q
    git config user.name "Workflow Test"
    git config user.email "workflow-test@example.com"
    prepare_contract
    mkdir -p tests

    cat > tests/repro.sh <<'EOF'
#!/usr/bin/env bash
echo "target reproduction is green"
exit 0
EOF
    cat > tests/test_all_pass.sh <<'EOF'
#!/usr/bin/env bash
echo "all tests passed"
exit 0
EOF
    cat > tests/test_all_knownfail.sh <<'EOF'
#!/usr/bin/env bash
echo "FAILED: stable known issue"
exit 1
EOF
    for name in core smoke lint; do
        cat > "tests/${name}.sh" <<EOF
#!/usr/bin/env bash
echo "${name} passed"
exit 0
EOF
    done
    cat > tests/bench.sh <<'EOF'
#!/usr/bin/env bash
cat bench.value
EOF
    printf '100\n' > bench.value
    chmod +x tests/*.sh

    if [ "$bench_mode" = "none" ]; then
        bench_cmd=""
    fi
    cat > .agents/workflow.config <<EOF
CONTRACT_PATH=".agents/PROJECT_CONTRACT.md"
TEST_DIR="tests"
TEST_CMD="bash tests/test_all_${test_mode}.sh"
CORE_REGRESSION_CMD="bash tests/core.sh"
SMOKE_CMD="bash tests/smoke.sh"
LINT_CMD="bash tests/lint.sh"
BENCH_CMD="${bench_cmd}"
BENCH_THRESHOLD="3"
BENCH_HIGHER_IS_BETTER="0"
PERF_CRITICAL="${perf_critical}"
EOF

    git add -A
    git commit -q -m "baseline fixtures"
    git tag pre-feature-stable
}

echo "== Static checks =="
bash -n "$WORKFLOW_PACK"/scripts/*.sh
node --check "$WORKFLOW_PACK/scripts/ui_tactile_kit.js"
for doc in \
    "README.md" \
    "计划工作流.md" \
    "程序修复工作流.md" \
    "UI审美与开源组件借鉴工作流.md" \
    "项目适配与契约初始化工作流.md" \
    "项目契约模板.md" \
    "工作流完善调研与实施计划.md"; do
    [ -f "${WORKFLOW_PACK}/${doc}" ] || { echo "FAIL: missing ${doc}" >&2; exit 1; }
done
echo "PASS: shell syntax, JS syntax, and linked core documents"

echo "== Missing contract and DRAFT gates =="
MISSING_DIR="${TMP_ROOT}/missing"
mkdir -p "$MISSING_DIR"
cd "$MISSING_DIR"
printf '# Existing Agent Rules\n\nKeep this file.\n' > AGENTS.md
cp AGENTS.md "${TMP_ROOT}/agents.before"
WORKFLOW_PACK_DIR="$WORKFLOW_PACK" "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
[ -f .agents/PROJECT_CONTRACT.md ] || { echo "FAIL: DRAFT contract was not created" >&2; exit 1; }
[ -f .agents/workflow.config ] || { echo "FAIL: local workflow config was not created" >&2; exit 1; }
cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/draft.before"
cp .agents/workflow.config "${TMP_ROOT}/config.before"
WORKFLOW_PACK_DIR="$WORKFLOW_PACK" "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
cmp -s .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/draft.before" \
    || { echo "FAIL: init script overwrote an existing contract" >&2; exit 1; }
cmp -s .agents/workflow.config "${TMP_ROOT}/config.before" \
    || { echo "FAIL: init script overwrote an existing workflow config" >&2; exit 1; }
cmp -s AGENTS.md "${TMP_ROOT}/agents.before" \
    || { echo "FAIL: init script modified an existing AGENTS.md" >&2; exit 1; }
expect_status 106 "watchdog rejects DRAFT contract" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_status 200 "fix attempt rejects DRAFT contract" \
    "$WORKFLOW_PACK/scripts/fix_attempt.sh" 1 "hypothesis"
expect_status 1 "baseline capture rejects non-Git workspace" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" stable
echo "PASS: init script is idempotent"

echo "== Healthy baseline and evidence gates =="
MAIN_DIR="${TMP_ROOT}/main"
setup_project "$MAIN_DIR" pass normal 1
expect_status 0 "capture trusted baseline" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable
expect_status 0 "all evidence gates pass" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_last_output "PASS" "healthy report is PASS, not PARTIAL"

cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/contract-hash.bak"
printf '\n# changed after baseline\n' >> .agents/PROJECT_CONTRACT.md
expect_status 104 "contract hash change is rejected before test diff audit" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_status 200 "fix attempt rejects a contract changed after baseline" \
    "$WORKFLOW_PACK/scripts/fix_attempt.sh" 2 "must not run with stale evidence"
mv "${TMP_ROOT}/contract-hash.bak" .agents/PROJECT_CONTRACT.md

printf '200\n' > bench.value
expect_status 103 "performance regression is rejected" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
printf '100\n' > bench.value

cp .agents/workflow.config "${TMP_ROOT}/workflow.config.bak"
perl -0pi -e 's/BENCH_CMD="bash tests\/bench.sh"/BENCH_CMD="bash tests\/bench_alt.sh"/' .agents/workflow.config
expect_status 106 "changed evidence command requires a new baseline" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
mv "${TMP_ROOT}/workflow.config.bak" .agents/workflow.config

cp .agents/workflow.config "${TMP_ROOT}/threshold.config.bak"
perl -0pi -e 's/BENCH_THRESHOLD="3"/BENCH_THRESHOLD="30"/' .agents/workflow.config
expect_status 106 "relaxed performance threshold requires a new baseline" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
mv "${TMP_ROOT}/threshold.config.bak" .agents/workflow.config

cp .agents/workflow.config "${TMP_ROOT}/signature.config.bak"
printf '\nFAILURE_SIGNATURE_CMD="grep -E FAILED"\n' >> .agents/workflow.config
expect_status 106 "changed failure signature command requires a new baseline" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
mv "${TMP_ROOT}/signature.config.bak" .agents/workflow.config

cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/contract.bak"
printf '\n# tampered after baseline\n' >> .agents/PROJECT_CONTRACT.md
expect_status 104 "contract tampering is rejected" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
mv "${TMP_ROOT}/contract.bak" .agents/PROJECT_CONTRACT.md

cp .agents/baseline/test.signatures "${TMP_ROOT}/test.signatures.bak"
printf 'SIGNATURE:injected_baseline_failure\n' >> .agents/baseline/test.signatures
expect_status 104 "baseline evidence tampering is rejected" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
mv "${TMP_ROOT}/test.signatures.bak" .agents/baseline/test.signatures

expect_status 0 "fix attempt accepts confirmed contract and baseline" \
    "$WORKFLOW_PACK/scripts/fix_attempt.sh" 1 "single verified hypothesis"

cp tests/repro.sh "${TMP_ROOT}/existing-repro.bak"
printf '\n# weakened existing reproduction\n' >> tests/repro.sh
expect_status 104 "existing reproduction test cannot exempt itself from tamper audit" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
mv "${TMP_ROOT}/existing-repro.bak" tests/repro.sh

cat > tests/new_repro.sh <<'EOF'
#!/usr/bin/env bash
echo "new reproduction is green"
exit 0
EOF
chmod +x tests/new_repro.sh
expect_status 0 "newly added reproduction test is accepted" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/new_repro.sh pre-feature-stable

echo "== Known baseline failures and explicit waivers =="
KNOWN_DIR="${TMP_ROOT}/known-failure"
setup_project "$KNOWN_DIR" knownfail normal 0
expect_status 0 "known baseline failure can be captured" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --allow-known-test-failures
expect_status 0 "known baseline failure is not a new regression" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_last_output "已确认的基线失败" "known failure is reported transparently"

UNKNOWN_DIR="${TMP_ROOT}/unknown-failure"
setup_project "$UNKNOWN_DIR" knownfail normal 0
expect_status 1 "unconfirmed baseline failure is rejected" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable

UNVERIFIED_DIR="${TMP_ROOT}/unverified"
setup_project "$UNVERIFIED_DIR" pass none 0
expect_status 0 "capture baseline without a performance command" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable
expect_status 106 "unverified evidence blocks PASS by default" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_status 0 "explicit waiver allows PARTIAL" \
    env ALLOW_UNVERIFIED=1 "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_last_output "PARTIAL" "waiver output is marked PARTIAL"

PERF_DIR="${TMP_ROOT}/perf-critical"
setup_project "$PERF_DIR" pass none 1
expect_status 0 "capture baseline with PERF_CRITICAL and no bench command" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable
expect_status 103 "PERF_CRITICAL requires a numeric performance command" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable

HIGHER_DIR="${TMP_ROOT}/higher-is-better"
setup_project "$HIGHER_DIR" pass normal 0
perl -0pi -e 's/BENCH_HIGHER_IS_BETTER="0"/BENCH_HIGHER_IS_BETTER="1"/' .agents/workflow.config
expect_status 0 "capture higher-is-better baseline" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable
printf '80\n' > bench.value
expect_status 103 "throughput drop is rejected" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
printf '120\n' > bench.value
expect_status 0 "throughput improvement passes" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable

echo "== Baseline integrity, missing commands, and command format =="
MISSING_EVIDENCE_DIR="${TMP_ROOT}/missing-evidence"
setup_project "$MISSING_EVIDENCE_DIR" pass normal 0
perl -0pi -e '
    s/CORE_REGRESSION_CMD="[^"]*"/CORE_REGRESSION_CMD=""/;
    s/SMOKE_CMD="[^"]*"/SMOKE_CMD=""/;
    s/LINT_CMD="[^"]*"/LINT_CMD=""/;
' .agents/workflow.config
expect_status 0 "baseline can record missing core, smoke, and lint evidence" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable
expect_status 106 "missing baseline evidence cannot produce PASS" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_status 0 "missing baseline evidence can produce PARTIAL by explicit waiver" \
    env ALLOW_UNVERIFIED=1 "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
expect_last_output "PARTIAL" "missing evidence waiver is marked PARTIAL"

UNTRACKED_DIR="${TMP_ROOT}/untracked-business-file"
setup_project "$UNTRACKED_DIR" pass normal 0
printf 'runtime override\n' > untracked.config
expect_status 1 "untracked business files cannot contaminate a baseline" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable

UNTRACKED_CONTRACT_DIR="${TMP_ROOT}/untracked-contract"
setup_project "$UNTRACKED_CONTRACT_DIR" pass normal 0
git rm --cached -q .agents/PROJECT_CONTRACT.md
git commit -q -m "remove contract from version control"
expect_status 1 "contract must be tracked before it can anchor a baseline" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable

ATOMIC_DIR="${TMP_ROOT}/atomic-baseline"
setup_project "$ATOMIC_DIR" pass normal 0
expect_status 0 "capture baseline before a failed recapture" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable
ORIGINAL_MANIFEST=$(cat .agents/baseline/manifest.env)
cat > tests/core.sh <<'EOF'
#!/usr/bin/env bash
echo "core failed"
exit 1
EOF
chmod +x tests/core.sh
git add tests/core.sh
git commit -q -m "break core for atomic baseline test"
git tag -f pre-feature-bad >/dev/null
expect_status 1 "failed baseline capture is rejected" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-bad
[ "$(cat .agents/baseline/manifest.env)" = "$ORIGINAL_MANIFEST" ] \
    || { echo "FAIL: failed capture replaced the previous trusted baseline" >&2; exit 1; }
echo "PASS: failed capture preserves the previous trusted baseline"
pass_count=$((pass_count + 1))

BENCH_FORMAT_DIR="${TMP_ROOT}/bench-format"
setup_project "$BENCH_FORMAT_DIR" pass normal 0
cat > tests/bench.sh <<'EOF'
#!/usr/bin/env bash
printf '100\nfinished\n'
EOF
chmod +x tests/bench.sh
git add tests/bench.sh
git commit -q -m "benchmark output with trailing log"
git tag -f pre-feature-bench-format >/dev/null
expect_status 1 "benchmark must end with the numeric metric" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-bench-format

ROLLBACK_DIR="${TMP_ROOT}/non-git-rollback"
mkdir -p "${ROLLBACK_DIR}/.agents/snapshots/stable"
cd "$ROLLBACK_DIR"
printf 'stable snapshot\n' > .agents/snapshots/stable/content.txt
printf 'current workspace\n' > content.txt
expect_status 0 "non-Git rollback dry-run succeeds" \
    "$WORKFLOW_PACK/scripts/rollback.sh" stable --dry-run
[ "$(cat content.txt)" = "current workspace" ] \
    || { echo "FAIL: rollback dry-run modified the non-Git workspace" >&2; exit 1; }
expect_status 0 "non-Git snapshot rollback succeeds" \
    "$WORKFLOW_PACK/scripts/rollback.sh" stable
[ "$(cat content.txt)" = "stable snapshot" ] \
    || { echo "FAIL: non-Git snapshot rollback did not restore content" >&2; exit 1; }
echo "PASS: non-Git rollback dry-run is read-only and restore works"
pass_count=$((pass_count + 1))

echo "== Pack sync, drift detection, and lean architecture invariants =="
expect_status 0 "workflow pack is in sync with root repository" \
    bash "$WORKFLOW_PACK/scripts/sync_pack.sh" --check

DRIFT_DIR="${TMP_ROOT}/pack-drift"
mkdir -p "$DRIFT_DIR/references" "$DRIFT_DIR/scripts" "$DRIFT_DIR/tests"
for f in "$WORKFLOW_PACK"/*.md; do [ -f "$f" ] && cp -p "$f" "$DRIFT_DIR/"; done
for f in "$WORKFLOW_PACK"/references/*; do [ -f "$f" ] && cp -p "$f" "$DRIFT_DIR/references/"; done
for f in "$WORKFLOW_PACK"/scripts/*; do [ -f "$f" ] && cp -p "$f" "$DRIFT_DIR/scripts/"; done
for f in "$WORKFLOW_PACK"/tests/*; do [ -f "$f" ] && cp -p "$f" "$DRIFT_DIR/tests/"; done
bash "$DRIFT_DIR/scripts/sync_pack.sh" --sync >/dev/null
printf '\n<!-- simulated pack drift -->\n' >> "$DRIFT_DIR/开设项目时直接拖动/核心守则.md"
expect_status 1 "pack drift check rejects modified file in 开设项目时直接拖动/" \
    bash "$DRIFT_DIR/scripts/sync_pack.sh" --check
bash "$DRIFT_DIR/scripts/sync_pack.sh" --sync >/dev/null
printf 'unexpected leftover\n' > "$DRIFT_DIR/开设项目时直接拖动/unexpected_leftover.md"
if bash "$DRIFT_DIR/scripts/sync_pack.sh" --check >/dev/null 2>&1; then
    echo "FAIL: pack drift check did not reject unexpected extra file in 开设项目时直接拖动/" >&2
    exit 1
fi

check_lean_architecture_invariants() {
    local spec file max_lines actual_lines kw tpl wf
    for spec in \
        "核心守则.md:75" \
        "任务交接卡模板.md:35" \
        "项目契约模板.md:105" \
        "计划工作流.md:130" \
        "程序修复工作流.md:140" \
        "UI审美与开源组件借鉴工作流.md:110" \
        "项目适配与契约初始化工作流.md:80" \
        "references/oss_dependency_guard.md:65" \
        "references/watchdog_and_recovery.md:85" \
        "references/ui_css_arsenal.md:140"; do
        file="${spec%%:*}"
        max_lines="${spec#*:}"
        [ -f "${WORKFLOW_PACK}/${file}" ] || { echo "missing file: ${file}" >&2; return 1; }
        actual_lines=$(wc -l < "${WORKFLOW_PACK}/${file}" | tr -d ' ')
        if [ "$actual_lines" -gt "$max_lines" ]; then
            echo "line budget exceeded: ${file} (${actual_lines} > ${max_lines})" >&2
            return 1
        fi
    done

    for kw in "PROJECT_CONTRACT.md" "PARTIAL" "复述" "需求对齐" "术语" "fix_attempt.sh" "rollback.sh" "TASK_CARD.md"; do
        if ! grep -Fq "$kw" "${WORKFLOW_PACK}/核心守则.md"; then
            echo "missing required rule keyword in 核心守则.md: ${kw}" >&2
            return 1
        fi
    done
    if ! grep -Eq '扩|做深不做大' "${WORKFLOW_PACK}/核心守则.md"; then
        echo "missing scope discipline keyword (扩|做深不做大) in 核心守则.md" >&2
        return 1
    fi

    for tpl in "项目契约模板.md" "任务交接卡模板.md"; do
        if ! perl -ne 'exit 1 if /\]\((?!https?:|mailto:|#)[^)]+\)/' "${WORKFLOW_PACK}/${tpl}"; then
            echo "relative markdown link found in template: ${tpl}" >&2
            return 1
        fi
    done

    for wf in "计划工作流.md" "程序修复工作流.md" "UI审美与开源组件借鉴工作流.md"; do
        for kw in "核心守则.md" "复述" "需求对齐" "watchdog_gate.sh"; do
            if ! grep -Fq "$kw" "${WORKFLOW_PACK}/${wf}"; then
                echo "missing required gate reference '${kw}' in ${wf}" >&2
                return 1
            fi
        done
    done
}
expect_status 0 "lean architecture budgets, strong rules, template isolation, and workflow gates hold" \
    check_lean_architecture_invariants

echo "== Custom TEST_DIR, repro stability, and scope boundary gates =="
SPEC_DIR="${TMP_ROOT}/custom-test-dir"
mkdir -p "$SPEC_DIR/spec" "$SPEC_DIR/src"
cd "$SPEC_DIR"
git init -q
git config user.name "Workflow Test"
git config user.email "workflow-test@example.com"
prepare_contract
cat > spec/test_sample.py <<'EOF'
import unittest


class TestSample(unittest.TestCase):
    def test_ok(self):
        self.assertEqual(1 + 1, 2)
EOF
cat > spec/repro.sh <<'EOF'
#!/usr/bin/env bash
echo "spec reproduction is green"
exit 0
EOF
for name in core smoke lint; do
    cat > "spec/${name}.sh" <<EOF
#!/usr/bin/env bash
echo "spec ${name} passed"
exit 0
EOF
done
cat > spec/bench.sh <<'EOF'
#!/usr/bin/env bash
cat bench.value
EOF
printf '100\n' > bench.value
printf 'v1\n' > src/app.txt
chmod +x spec/*.sh
cat > .agents/workflow.config <<'EOF'
CONTRACT_PATH=".agents/PROJECT_CONTRACT.md"
TEST_DIR="spec"
TEST_CMD=""
CORE_REGRESSION_CMD="bash spec/core.sh"
SMOKE_CMD="bash spec/smoke.sh"
LINT_CMD="bash spec/lint.sh"
BENCH_CMD="bash spec/bench.sh"
BENCH_THRESHOLD="3"
BENCH_HIGHER_IS_BETTER="0"
PERF_CRITICAL="0"
EOF
git add -A
git commit -q -m "custom spec baseline fixtures"
git tag pre-spec-stable

expect_status 0 "capture baseline auto-detects custom TEST_DIR=spec without tests/" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-spec-stable
grep -q 'BASELINE_TEST_STATUS="0"' .agents/baseline/manifest.env \
    || { echo "FAIL: custom TEST_DIR=spec did not execute auto-detected tests" >&2; exit 1; }

expect_status 0 "watchdog passes with custom TEST_DIR=spec" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" spec/repro.sh pre-spec-stable
grep -qF "PASS" "$LAST_OUTPUT" \
    || { echo "FAIL: custom TEST_DIR=spec watchdog output did not include PASS" >&2; exit 1; }

FLAKY_COUNTER="${TMP_ROOT}/flaky.count"
printf '0\n' > "$FLAKY_COUNTER"
cat > "${TMP_ROOT}/flaky_repro.sh" <<EOF
#!/usr/bin/env bash
c=\$(cat "${FLAKY_COUNTER}")
c=\$((c + 1))
printf '%s\n' "\$c" > "${FLAKY_COUNTER}"
[ "\$c" -lt 2 ]
EOF
chmod +x "${TMP_ROOT}/flaky_repro.sh"
flaky_status=0
env REPRO_REPEAT=3 "$WORKFLOW_PACK/scripts/watchdog_gate.sh" "${TMP_ROOT}/flaky_repro.sh" pre-spec-stable >"$LAST_OUTPUT" 2>&1 || flaky_status=$?
if [ "$flaky_status" -ne 101 ]; then
    echo "FAIL: REPRO_REPEAT=3 expected exit 101 on flaky repro, got ${flaky_status}" >&2
    sed 's/^/    /' "$LAST_OUTPUT" >&2
    exit 1
fi

mkdir -p docs
printf 'out of scope\n' > docs/outside.txt
scope_path_status=0
env ALLOWED_PATHS="src/" "$WORKFLOW_PACK/scripts/watchdog_gate.sh" spec/repro.sh pre-spec-stable >"$LAST_OUTPUT" 2>&1 || scope_path_status=$?
if [ "$scope_path_status" -ne 109 ]; then
    echo "FAIL: ALLOWED_PATHS expected exit 109 on out-of-scope file, got ${scope_path_status}" >&2
    sed 's/^/    /' "$LAST_OUTPUT" >&2
    exit 1
fi
rm -rf docs

printf 'v2\n' > src/app.txt
printf 'extra\n' > src/extra.txt
scope_count_status=0
env MAX_DIFF_FILES=1 ALLOWED_PATHS="src/" "$WORKFLOW_PACK/scripts/watchdog_gate.sh" spec/repro.sh pre-spec-stable >"$LAST_OUTPUT" 2>&1 || scope_count_status=$?
if [ "$scope_count_status" -ne 109 ]; then
    echo "FAIL: MAX_DIFF_FILES=1 expected exit 109 on 2 changed files, got ${scope_count_status}" >&2
    sed 's/^/    /' "$LAST_OUTPUT" >&2
    exit 1
fi
git checkout -q -- src/app.txt
rm -f src/extra.txt

echo "== Dummy command blocking and waiver ADR governance =="
DUMMY_BASE_DIR="${TMP_ROOT}/dummy-baseline"
setup_project "$DUMMY_BASE_DIR" pass normal 0
perl -0pi -e 's/SMOKE_CMD="[^"]*"/SMOKE_CMD="true"/' .agents/workflow.config
expect_status 1 "capture baseline rejects dummy SMOKE_CMD=true" \
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable
grep -qF "假命令" "$LAST_OUTPUT" \
    || { echo "FAIL: capture_baseline did not reject dummy command with expected diagnostic" >&2; exit 1; }

DUMMY_GATE_DIR="${TMP_ROOT}/dummy-gate"
setup_project "$DUMMY_GATE_DIR" pass normal 0
"$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable >/dev/null
perl -0pi -e 's/LINT_CMD="[^"]*"/LINT_CMD="exit 0"/' .agents/workflow.config
expect_status 106 "watchdog rejects dummy LINT_CMD=exit 0" \
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
grep -qF "拒绝空操作假验证命令" "$LAST_OUTPUT" \
    || { echo "FAIL: watchdog did not reject dummy command with expected diagnostic" >&2; exit 1; }

WAIVER_ADR_DIR="${TMP_ROOT}/waiver-adr"
setup_project "$WAIVER_ADR_DIR" pass none 0
"$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable >/dev/null
rm -rf .agents/decisions
expect_status 0 "ALLOW_UNVERIFIED=1 without ADR warns and reports PARTIAL" \
    env ALLOW_UNVERIFIED=1 "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
[ "$(grep -cF "WARN" "$LAST_OUTPUT" || true)" -ge 1 ] \
    && [ "$(grep -cF "PARTIAL" "$LAST_OUTPUT" || true)" -ge 1 ] \
    && [ "$(grep -cF "PASS:" "$LAST_OUTPUT" || true)" -eq 0 ] \
    && [ "$(grep -cF "看门狗结论 PASS" "$LAST_OUTPUT" || true)" -eq 0 ] \
    || { echo "FAIL: ALLOW_UNVERIFIED=1 output must contain WARN and PARTIAL without PASS" >&2; sed 's/^/    /' "$LAST_OUTPUT" >&2; exit 1; }

expect_status 106 "REQUIRE_WAIVER_ADR=1 blocks ALLOW_UNVERIFIED=1 without ADR" \
    env ALLOW_UNVERIFIED=1 REQUIRE_WAIVER_ADR=1 "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable

mkdir -p .agents/decisions
cat > .agents/decisions/ADR-001.md <<'EOF'
# ADR-001: Benchmark waiver

Benchmark runner is unavailable in this isolated fixture.
EOF
expect_status 0 "REQUIRE_WAIVER_ADR=1 allows PARTIAL once ADR exists" \
    env ALLOW_UNVERIFIED=1 REQUIRE_WAIVER_ADR=1 "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable
[ "$(grep -cF "PARTIAL" "$LAST_OUTPUT" || true)" -ge 1 ] \
    || { echo "FAIL: ADR-backed waiver output must contain PARTIAL" >&2; sed 's/^/    /' "$LAST_OUTPUT" >&2; exit 1; }

echo "== TASK_CARD lifecycle and non-interference =="
TASK_CARD_DIR="${TMP_ROOT}/task-card"
setup_project "$TASK_CARD_DIR" pass normal 0
expect_status 0 "task_card.sh init creates .agents/TASK_CARD.md" \
    env WORKFLOW_PACK_DIR="$WORKFLOW_PACK" "$WORKFLOW_PACK/scripts/task_card.sh" init T-104 fix M
[ -s .agents/TASK_CARD.md ] || { echo "FAIL: .agents/TASK_CARD.md was not created" >&2; exit 1; }

expect_status 1 "task_card.sh --validate rejects unresolved placeholders" \
    "$WORKFLOW_PACK/scripts/task_card.sh" --validate

perl -0pi -e 's/\{\{[^}]*\}\}/confirmed-task-state/g' .agents/TASK_CARD.md
expect_status 0 "task_card.sh --validate accepts filled TASK_CARD" \
    "$WORKFLOW_PACK/scripts/task_card.sh" --validate

verify_task_card_non_interference() {
    local gate_out="${TMP_ROOT}/task-card-gate.log"
    local fix_out="${TMP_ROOT}/task-card-fix.log"

    [ -f .agents/TASK_CARD.md ] || { echo "missing .agents/TASK_CARD.md" >&2; return 1; }
    "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable || {
        echo "capture_baseline.sh failed with active TASK_CARD.md" >&2
        return 1
    }
    "$WORKFLOW_PACK/scripts/watchdog_gate.sh" tests/repro.sh pre-feature-stable >"$gate_out" 2>&1 || {
        cat "$gate_out" >&2
        echo "watchdog_gate.sh failed with active TASK_CARD.md" >&2
        return 1
    }
    grep -qF "PASS" "$gate_out" || {
        cat "$gate_out" >&2
        echo "watchdog_gate.sh did not output PASS with active TASK_CARD.md" >&2
        return 1
    }

    rm -f .agents/TASK_CARD.md .agents/HANDOFF.md
    env ALLOW_SECOND_OPINION=1 "$WORKFLOW_PACK/scripts/fix_attempt.sh" 104 "verify second opinion warning without task card" >"$fix_out" 2>&1 || {
        cat "$fix_out" >&2
        echo "fix_attempt.sh failed under ALLOW_SECOND_OPINION=1" >&2
        return 1
    }
    grep -qF "WARN:" "$fix_out" || {
        cat "$fix_out" >&2
        echo "fix_attempt.sh did not output WARN without TASK_CARD.md" >&2
        return 1
    }
}
expect_status 0 "active TASK_CARD does not interfere with baseline/watchdog and missing card warns on second opinion" \
    verify_task_card_non_interference

echo "ALL PASS: ${pass_count} assertions"
