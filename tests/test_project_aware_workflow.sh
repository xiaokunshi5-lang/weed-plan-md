#!/usr/bin/env bash
# Comprehensive clean-slate v2 regression test suite for WEED PLAN.MD.
# All test fixtures live strictly inside /tmp and are cleaned up on EXIT.
# Never mutates the workflow repository or $HOME.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
WORKFLOW_PACK=$(cd "${SCRIPT_DIR}/.." && pwd -P)
PACK_DIR="${WORKFLOW_PACK}/开设项目时直接拖动"
TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/workflow-v2-test.XXXXXX")
LAST_OUTPUT="${TMP_ROOT}/last-output.log"
trap 'chmod -R u+w "$TMP_ROOT" 2>/dev/null || true; rm -rf "$TMP_ROOT"' EXIT

export LC_ALL=C

PASS_COUNT=0

pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    printf 'PASS: %s\n' "$*"
}

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    if [ -s "$LAST_OUTPUT" ]; then
        printf -- '--- last output ---\n' >&2
        sed 's/^/    /' "$LAST_OUTPUT" >&2
    fi
    exit 1
}

expect_status() {
    local expected="$1" label="$2"
    shift 2
    local status=0
    "$@" >"$LAST_OUTPUT" 2>&1 || status=$?
    if [ "$status" -ne "$expected" ]; then
        printf 'FAIL: %s (expected exit %s, got %s)\n' "$label" "$expected" "$status" >&2
        sed 's/^/    /' "$LAST_OUTPUT" >&2
        exit 1
    fi
    pass "$label"
}

expect_output() {
    local needle="$1" label="$2"
    if ! grep -Fq "$needle" "$LAST_OUTPUT"; then
        printf 'FAIL: %s (missing output: %s)\n' "$label" "$needle" >&2
        sed 's/^/    /' "$LAST_OUTPUT" >&2
        exit 1
    fi
    pass "$label"
}

expect_not_output() {
    local needle="$1" label="$2"
    if grep -Fq "$needle" "$LAST_OUTPUT"; then
        printf 'FAIL: %s (unexpected output present: %s)\n' "$label" "$needle" >&2
        sed 's/^/    /' "$LAST_OUTPUT" >&2
        exit 1
    fi
    pass "$label"
}

init_git_repo() {
    local dir="$1"
    mkdir -p "$dir"
    cd "$dir"
    git init -q
    git config user.name "Workflow V2 Test"
    git config user.email "workflow-v2-test@example.com"
}

confirm_contract_in_cwd() {
    local prot1="${1:-src/theme/tokens.css}"
    local prot2="${2:-src/core/kernel.js}"
    local arch1="${3:-src/app.txt}"
    local arch2="${4:-tests/repro.sh}"
    local hyp1="${5:-src/legacy_hint.txt}"

    P1="$prot1" P2="$prot2" A1="$arch1" A2="$arch2" H1="$hyp1" perl -0pi -e '
        s/contract_status: DRAFT/contract_status: CONFIRMED/;
        s/confirmed_at: ""/confirmed_at: "2026-12-06"/;
        s/confirmed_by: ""/confirmed_by: "automated-v2-test"/;
        s/\{\{PROTECTED_PATH_GLOB_1\}\}/$ENV{P1}/g;
        s/\{\{PROTECTED_PATH_GLOB_2\}\}/$ENV{P2}/g;
        s/\{\{ARCH_ANCHOR_PATH_1\}\}/$ENV{A1}/g;
        s/\{\{ARCH_ANCHOR_PATH_2\}\}/$ENV{A2}/g;
        s/\{\{HYPOTHESIS_ANCHOR\}\}/$ENV{H1}/g;
        s/\{\{[^}]*\}\}/confirmed-v2-rule/g;
    ' .agents/PROJECT_CONTRACT.md
}

# Create a full R2/R3/M4 test fixture repo with committed CONFIRMED v2 contract and test scripts.
setup_full_project() {
    local root="$1"
    local bench_cmd="${2-bash tests/bench.sh}"
    local perf_critical="${3:-0}"
    local oracle_paths="${4:-}"
    local fail_trigger="${TMP_ROOT}/trigger-$(basename "$root").fail"
    local flake_trigger="${TMP_ROOT}/trigger-$(basename "$root").flake"
    rm -f "$fail_trigger" "$flake_trigger"

    init_git_repo "$root"
    mkdir -p src src/theme src/core tests oracle

    printf '/* button */\n.btn { padding: 4px; }\n' > src/button.css
    printf ':root { --brand: #111; }\n' > src/theme/tokens.css
    printf 'export const kernel = 1;\n' > src/core/kernel.js
    printf 'app-v1\n' > src/app.txt
    printf 'leaf-change-v1\n' > src/leaf_change.txt
    printf 'unrelated-v1\n' > src/unrelated_module.py
    printf '100\n' > bench.value

    cat > oracle/judge.sh <<'EOF'
#!/usr/bin/env bash
echo "oracle verdict ok"
exit 0
EOF
    cat > tests/repro.sh <<'EOF'
#!/usr/bin/env bash
echo "target reproduction is green"
exit 0
EOF
    cat > tests/test_all.sh <<EOF
#!/usr/bin/env bash
if [ -f "${fail_trigger}" ]; then
    echo "FAILED: test_new_regression_case"
    exit 1
fi
if [ -f "${flake_trigger}" ]; then
    echo "FAILED: test_network_timeout_flake"
    exit 1
fi
echo "all tests passed"
exit 0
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
    chmod +x tests/*.sh oracle/judge.sh

    git add -A
    git commit -q -m "initial source and tests"

    WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
    confirm_contract_in_cwd "src/theme/tokens.css" "src/core/kernel.js" "src/app.txt" "tests/repro.sh" "src/legacy_hint.txt"

    cat > .agents/workflow.config <<EOF
CONTRACT_PATH=".agents/PROJECT_CONTRACT.md"
TEST_DIR="tests"
TEST_CMD="bash tests/test_all.sh"
CORE_REGRESSION_CMD="bash tests/core.sh"
SMOKE_CMD="bash tests/smoke.sh"
LINT_CMD="bash tests/lint.sh"
BENCH_CMD="${bench_cmd}"
BENCH_BUDGET_PCT="3"
BENCH_THRESHOLD=""
BENCH_HIGHER_IS_BETTER="0"
PERF_CRITICAL="${perf_critical}"
REPRO_REPEAT="1"
FAILURE_SIGNATURE_CMD=""
PROTECTED_PATHS=""
ORACLE_PATHS="${oracle_paths}"
MAX_ATTEMPTS="4"
EOF

    git add .agents/.gitignore .agents/PROJECT_CONTRACT.md
    git commit -q -m "commit confirmed v2 contract"
    git tag pre-feature-stable
}

# ==============================================================================
# A. Architecture, Budgets & Anti-Leakage
# ==============================================================================
echo "== A. Architecture, Budgets & Anti-Leakage =="

check_line_budgets() {
    local spec file max_lines actual_lines
    for spec in \
        "核心守则.md:100" \
        "工程交付手册.md:170" \
        "高标攻坚手册.md:150" \
        "项目契约手册.md:110" \
        "UI工程与审美手册.md:140" \
        "项目契约模板.md:110" \
        "任务交接卡模板.md:35"; do
        file="${spec%%:*}"
        max_lines="${spec#*:}"
        [ -f "${WORKFLOW_PACK}/${file}" ] || { echo "missing file: ${file}" >&2; return 1; }
        actual_lines=$(wc -l < "${WORKFLOW_PACK}/${file}" | tr -d ' ')
        if [ "$actual_lines" -gt "$max_lines" ]; then
            echo "line budget exceeded: ${file} (${actual_lines} > ${max_lines})" >&2
            return 1
        fi
    done
}
expect_status 0 "all 7 v2 core docs and templates stay within line budgets" check_line_budgets

check_zero_legacy_and_references() {
    local legacy base
    for base in "$WORKFLOW_PACK" "$PACK_DIR"; do
        if [ -e "${base}/references" ]; then
            echo "legacy references/ directory still exists in ${base}" >&2
            return 1
        fi
        for legacy in \
            "计划工作流.md" \
            "程序修复工作流.md" \
            "UI审美与开源组件借鉴工作流.md" \
            "项目适配与契约初始化工作流.md" \
            "遇到什么任务就看什么.md"; do
            if [ -e "${base}/${legacy}" ]; then
                echo "legacy v1 doc still exists: ${base}/${legacy}" >&2
                return 1
            fi
        done
    done
}
expect_status 0 "zero references/ directory and zero legacy v1 docs in root and starter pack" check_zero_legacy_and_references

check_template_link_isolation() {
    local tpl
    for tpl in "项目契约模板.md" "任务交接卡模板.md"; do
        if ! perl -ne 'exit 1 if /\]\((?!https?:|mailto:|#)[^)]+\)/' "${WORKFLOW_PACK}/${tpl}"; then
            echo "relative markdown link found in ${tpl}" >&2
            return 1
        fi
    done
}
expect_status 0 "zero relative Markdown links inside 项目契约模板.md and 任务交接卡模板.md" check_template_link_isolation

check_zero_leaked_jargon() {
    local md
    while IFS= read -r md; do
        if grep -Fq '观点二' "$md"; then
            echo "leaked internal jargon '观点二' in ${md}" >&2
            return 1
        fi
    done < <(
        find "$WORKFLOW_PACK" -maxdepth 1 -type f -name '*.md'
        find "$PACK_DIR" -type f -name '*.md'
    )
}
expect_status 0 "zero leaked internal jargon (观点二) across all root and starter-pack Markdown files" check_zero_leaked_jargon

check_required_v2_semantics() {
    local kw combined="${TMP_ROOT}/v2-docs-combined.txt"
    cat \
        "${WORKFLOW_PACK}/核心守则.md" \
        "${WORKFLOW_PACK}/工程交付手册.md" \
        "${WORKFLOW_PACK}/高标攻坚手册.md" \
        "${WORKFLOW_PACK}/项目契约手册.md" \
        "${WORKFLOW_PACK}/UI工程与审美手册.md" \
        "${WORKFLOW_PACK}/项目契约模板.md" \
        "${WORKFLOW_PACK}/任务交接卡模板.md" >"$combined"

    for kw in "复述" "PASS" "PARTIAL" "FAIL" "WAIVED" "R0" "M4" "oracle.sha256" "L1" "L2" "L3"; do
        if ! grep -Fq "$kw" "$combined"; then
            echo "missing required v2 semantic keyword across v2 docs: ${kw}" >&2
            return 1
        fi
    done
    # Core 0-Hop kernel itself must state the core verdict & epistemic taxonomy
    for kw in "复述" "PASS" "PARTIAL" "FAIL" "WAIVED" "R0" "M4" "L1" "L2" "L3"; do
        if ! grep -Fq "$kw" "${WORKFLOW_PACK}/核心守则.md"; then
            echo "missing required v2 semantic keyword in 核心守则.md: ${kw}" >&2
            return 1
        fi
    done
}
expect_status 0 "required v2 semantics present across docs and 核心守则.md" check_required_v2_semantics

expect_status 0 "sync_pack.sh --check passes in root repository" \
    bash "${WORKFLOW_PACK}/scripts/sync_pack.sh" --check
expect_output "18 files" "sync_pack.sh --check verifies all 18 whitelisted pack files"

# Isolated pack drift test in /tmp
DRIFT_DIR="${TMP_ROOT}/pack-drift"
mkdir -p "$DRIFT_DIR/scripts" "$DRIFT_DIR/本地交接"
cp -p "$WORKFLOW_PACK/本地交接/.gitignore" "$DRIFT_DIR/本地交接/"
for f in "$WORKFLOW_PACK"/*.md; do [ -f "$f" ] && cp -p "$f" "$DRIFT_DIR/"; done
for f in "$WORKFLOW_PACK"/scripts/*; do [ -f "$f" ] && cp -p "$f" "$DRIFT_DIR/scripts/"; done
bash "$DRIFT_DIR/scripts/sync_pack.sh" --sync >/dev/null
printf '\n<!-- simulated drift -->\n' >> "$DRIFT_DIR/开设项目时直接拖动/核心守则.md"
expect_status 1 "sync_pack.sh --check rejects drifted file in starter pack" \
    bash "$DRIFT_DIR/scripts/sync_pack.sh" --check
bash "$DRIFT_DIR/scripts/sync_pack.sh" --sync >/dev/null
printf 'unexpected extra\n' > "$DRIFT_DIR/开设项目时直接拖动/unexpected_leftover.md"
expect_status 1 "sync_pack.sh --check rejects unexpected extra file in starter pack" \
    bash "$DRIFT_DIR/scripts/sync_pack.sh" --check

# ==============================================================================
# B. init_project_contract.sh & contract_check.sh
# ==============================================================================
echo "== B. init_project_contract.sh & contract_check.sh =="

B_DIR="${TMP_ROOT}/contract-suite"
init_git_repo "$B_DIR"
mkdir -p src src/theme src/core tests
printf 'core-v1\n' > src/core.txt
printf ':root { --c: #000; }\n' > src/theme/tokens.css
printf 'export const k = 1;\n' > src/core/kernel.js
printf 'repro\n' > tests/repro.sh
git add -A
git commit -q -m "initial commit for contract test"
INIT_SHA=$(git rev-parse --short HEAD)
TODAY_STR=$(date +%Y-%m-%d)

expect_status 0 "init_project_contract.sh initializes v2 .agents/ structure" \
    env WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh"

verify_init_outputs() {
    [ -f .agents/PROJECT_CONTRACT.md ] || { echo "missing PROJECT_CONTRACT.md" >&2; return 1; }
    [ -f .agents/.gitignore ] || { echo "missing .agents/.gitignore" >&2; return 1; }
    [ -f .agents/workflow.config ] || { echo "missing .agents/workflow.config" >&2; return 1; }
    grep -Fq "project_name: \"contract-suite\"" .agents/PROJECT_CONTRACT.md || { echo "PROJECT_NAME not populated" >&2; return 1; }
    grep -Fq "last_audit_commit: \"${INIT_SHA}\"" .agents/PROJECT_CONTRACT.md || { echo "HEAD_SHA not populated" >&2; return 1; }
    grep -Fq "last_audit_date: \"${TODAY_STR}\"" .agents/PROJECT_CONTRACT.md || { echo "TODAY not populated" >&2; return 1; }
    ! grep -Eq '\{\{(PROJECT_NAME|HEAD_SHA|TODAY)\}\}' .agents/PROJECT_CONTRACT.md || { echo "unsubstituted metadata placeholders remain" >&2; return 1; }
    grep -Fq 'PROTECTED_PATHS=' .agents/workflow.config || { echo "missing PROTECTED_PATHS in workflow.config" >&2; return 1; }
    grep -Fq 'ORACLE_PATHS=' .agents/workflow.config || { echo "missing ORACLE_PATHS in workflow.config" >&2; return 1; }
    grep -Fq 'MAX_ATTEMPTS=' .agents/workflow.config || { echo "missing MAX_ATTEMPTS in workflow.config" >&2; return 1; }
    grep -Fq '!PROJECT_CONTRACT.md' .agents/.gitignore || { echo "missing !PROJECT_CONTRACT.md in .agents/.gitignore" >&2; return 1; }
}
expect_status 0 "init_project_contract.sh populates metadata, .gitignore, and v2 workflow.config keys" verify_init_outputs

cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/b-contract.before"
cp .agents/workflow.config "${TMP_ROOT}/b-config.before"
cp .agents/.gitignore "${TMP_ROOT}/b-ignore.before"
expect_status 0 "init_project_contract.sh re-run succeeds non-destructively" \
    env WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh"
cmp -s .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/b-contract.before" \
    && cmp -s .agents/workflow.config "${TMP_ROOT}/b-config.before" \
    && cmp -s .agents/.gitignore "${TMP_ROOT}/b-ignore.before" \
    || fail "init_project_contract.sh clobbered existing files on re-run"
pass "init_project_contract.sh is non-clobbering on re-run"

# Confirm contract with real anchors pointing to committed files
confirm_contract_in_cwd "src/theme/tokens.css" "src/core/kernel.js" "src/core.txt" "tests/repro.sh" "src/nonexistent_hypothesis.txt"
cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/b-contract.valid"

expect_status 0 "valid v2 contract passes contract_check.sh --require" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require
expect_output "CONTRACT_STATUS=OK" "valid v2 contract reports CONTRACT_STATUS=OK"

# Epistemic isolation checks (Exit 107)
cp "${TMP_ROOT}/b-contract.valid" .agents/PROJECT_CONTRACT.md
perl -0pi -e 's/(^\| L1-05 \|[^\n]*\n)/$1| L1-BAD | L3 | user | - | UNVERIFIED | illegal L3 in L1 |\n/m' .agents/PROJECT_CONTRACT.md
expect_status 107 "contract_check.sh rejects L3 authority row inside ## L1. (Exit 107)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require

cp "${TMP_ROOT}/b-contract.valid" .agents/PROJECT_CONTRACT.md
perl -0pi -e 's/(^\| L1-05 \|[^\n]*\n)/$1| L1-AI | L1 | ai | - | UNVERIFIED | illegal ai source in L1 |\n/m' .agents/PROJECT_CONTRACT.md
expect_status 107 "contract_check.sh rejects ai source row inside ## L1. (Exit 107)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require

cp "${TMP_ROOT}/b-contract.valid" .agents/PROJECT_CONTRACT.md
perl -0pi -e 's/(^\| L2-ARCH-02 \|[^\n]*\n)/$1| L2-BAD | L3 | code | src\/core.txt | UNVERIFIED | illegal L3 in L2 |\n/m' .agents/PROJECT_CONTRACT.md
expect_status 107 "contract_check.sh rejects L3 authority row inside ## L2. (Exit 107)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require

cp "${TMP_ROOT}/b-contract.valid" .agents/PROJECT_CONTRACT.md
perl -0pi -e 's/(^\| L2-ARCH-02 \|[^\n]*\n)/$1| L2-AI | L2 | ai | src\/core.txt | UNVERIFIED | illegal ai source in L2 |\n/m' .agents/PROJECT_CONTRACT.md
expect_status 107 "contract_check.sh rejects ai source row inside ## L2. (Exit 107)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require

cp "${TMP_ROOT}/b-contract.valid" .agents/PROJECT_CONTRACT.md
perl -0pi -e 's/(^\| L3-01 \|[^\n]*\n)/$1| L3-BAD | L1 | user | - | UNVERIFIED | illegal L1 in L3 |\n/m' .agents/PROJECT_CONTRACT.md
expect_status 107 "contract_check.sh rejects L1 authority row inside ## L3. (Exit 107)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require

# Valid L3 row with missing anchor & old commit SHA must NEVER fail or trigger STALE
cp "${TMP_ROOT}/b-contract.valid" .agents/PROJECT_CONTRACT.md
S="$INIT_SHA" perl -0pi -e 's/(^\| L3-01 \|[^\n]*\n)/$1| L3-02 | L3 | ai | `src\/missing_guess.txt` | $ENV{S}, 2026-12-06 | unverified AI guess |\n/m' .agents/PROJECT_CONTRACT.md
expect_status 0 "valid ## L3. row never causes failure or stale error even with --strict-stale" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require --strict-stale
expect_output "CONTRACT_STATUS=OK" "valid ## L3. row keeps CONTRACT_STATUS=OK"
expect_output "STALE_COUNT=0" "valid ## L3. row keeps STALE_COUNT=0"

# Git-anchor staleness
cp "${TMP_ROOT}/b-contract.valid" .agents/PROJECT_CONTRACT.md
printf 'core-v2-modified\n' > src/core.txt
git add src/core.txt
git commit -q -m "modify L2-anchored src/core.txt"
NEW_SHA=$(git rev-parse --short HEAD)

expect_status 0 "contract_check.sh (non-strict) exits 0 and flags STALE on modified L2 anchor" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh"
expect_output "STALE:" "modified L2 anchor emits STALE: diagnostic"
expect_output "CONTRACT_STATUS=STALE" "modified L2 anchor emits CONTRACT_STATUS=STALE"

expect_status 108 "contract_check.sh --strict-stale exits 108 on stale L2 anchor" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --strict-stale
expect_output "STALE:" "--strict-stale includes STALE: details"

OLD_S="$INIT_SHA" NEW_S="$NEW_SHA" perl -0pi -e 's/(\| L2-ARCH-01 \| L2 \| code \| `src\/core\.txt` \| )\Q$ENV{OLD_S}\E/$1$ENV{NEW_S}/' .agents/PROJECT_CONTRACT.md
expect_status 0 "updating L2 last_verified to new HEAD clears STALE under --strict-stale" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --strict-stale
expect_output "CONTRACT_STATUS=OK" "refreshed L2 anchor restores CONTRACT_STATUS=OK"
expect_output "STALE_COUNT=0" "refreshed L2 anchor restores STALE_COUNT=0"

# --protected-paths extraction (L2-PATH-* + workflow.config PROTECTED_PATHS)
perl -pi -e 's|^PROTECTED_PATHS=.*$|PROTECTED_PATHS="config/global.json:packages/shared/"|' .agents/workflow.config
expect_status 0 "contract_check.sh --protected-paths extracts L2-PATH-* and config PROTECTED_PATHS" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --protected-paths
expect_output "src/theme/tokens.css" "--protected-paths includes L2-PATH-01"
expect_output "src/core/kernel.js" "--protected-paths includes L2-PATH-02"
expect_output "config/global.json" "--protected-paths includes config path 1"
expect_output "packages/shared/" "--protected-paths includes config path 2"

# --l1-hash invariance on L2/L3 changes and sensitivity on L1 changes
L1_HASH_BASE=$(bash "$WORKFLOW_PACK/scripts/contract_check.sh" --l1-hash)
[ -n "$L1_HASH_BASE" ] || fail "--l1-hash returned empty hash"
cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/b-contract.hashbase"

perl -0pi -e 's/(\| L2-ARCH-02 \|[^\n]*confirmed-v2-rule)/${1}-updated-l2/' .agents/PROJECT_CONTRACT.md
L1_HASH_AFTER_L2=$(bash "$WORKFLOW_PACK/scripts/contract_check.sh" --l1-hash)
[ "$L1_HASH_AFTER_L2" = "$L1_HASH_BASE" ] || fail "--l1-hash changed after modifying ## L2."
pass "--l1-hash stays identical when ## L2. changes"

perl -0pi -e 's/(\| L3-01 \|[^\n]*confirmed-v2-rule)/${1}-updated-l3/' .agents/PROJECT_CONTRACT.md
L1_HASH_AFTER_L3=$(bash "$WORKFLOW_PACK/scripts/contract_check.sh" --l1-hash)
[ "$L1_HASH_AFTER_L3" = "$L1_HASH_BASE" ] || fail "--l1-hash changed after modifying ## L3."
pass "--l1-hash stays identical when ## L3. changes"

perl -0pi -e 's/(\| L1-01 \|[^\n]*confirmed-v2-rule)/${1}-mutated-l1/' .agents/PROJECT_CONTRACT.md
L1_HASH_AFTER_L1=$(bash "$WORKFLOW_PACK/scripts/contract_check.sh" --l1-hash)
[ "$L1_HASH_AFTER_L1" != "$L1_HASH_BASE" ] || fail "--l1-hash did not change after modifying ## L1."
pass "--l1-hash changes when ## L1. changes"

# Non-Git folder -> CONTRACT_STATUS=PARTIAL, exit 0
B_NONGIT="${TMP_ROOT}/contract-nongit"
mkdir -p "$B_NONGIT"
cd "$B_NONGIT"
WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
expect_status 0 "contract_check.sh exits 0 in non-Git folder" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh"
expect_output "CONTRACT_STATUS=PARTIAL" "non-Git folder reports CONTRACT_STATUS=PARTIAL"

# ==============================================================================
# C. diff_risk_check.sh
# ==============================================================================
echo "== C. diff_risk_check.sh =="

C_DIR="${TMP_ROOT}/diff-risk-suite"
init_git_repo "$C_DIR"
mkdir -p src src/theme src/core migrations
printf '.btn { color: red; }\n' > src/button.css
printf ':root { --brand: #111; }\n' > src/theme/tokens.css
printf 'export const k = 1;\n' > src/core/kernel.js
for i in 1 2 3 4; do
    printf 'export const leaf%s = %s;\n' "$i" "$i" > "src/leaf${i}.js"
done
printf 'SELECT 1;\n' > migrations/001.sql
git add -A
git commit -q -m "initial diff risk fixtures"

WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
confirm_contract_in_cwd "src/theme/tokens.css" "src/core/kernel.js" "src/button.css" "src/leaf1.js" "src/leaf2.js"
git add .agents/.gitignore .agents/PROJECT_CONTRACT.md
git commit -q -m "commit contract for diff risk"

# C1: 1 local leaf file (small LOC) with --declared R0 -> R0, OK, exit 0
printf '.btn { color: blue; }\n' >> src/button.css
expect_status 0 "diff_risk_check: 1 local leaf file under --declared R0 passes" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R0" "1 leaf file observed as R0"
expect_output "VERDICT=OK" "1 leaf file verdict is OK"
git checkout -q -- src/button.css

# C2: 1 file matching L2 protected path (src/theme/tokens.css) with --declared R0 -> R2, ESCALATE_RISK, exit 110
printf ':root { --brand: #222; }\n' >> src/theme/tokens.css
expect_status 110 "diff_risk_check: L2 protected path src/theme/tokens.css escalates --declared R0 (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R2" "protected theme tokens observed as R2"
expect_output "VERDICT=ESCALATE_RISK" "protected theme tokens verdict is ESCALATE_RISK"
git checkout -q -- src/theme/tokens.css

# Also verify custom non-builtin L2-PATH-02 (src/core/kernel.js) escalates R0 -> R2
printf 'export const k2 = 2;\n' >> src/core/kernel.js
expect_status 110 "diff_risk_check: custom L2-PATH-02 src/core/kernel.js escalates --declared R0 (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R2" "custom L2 protected path observed as R2"
git checkout -q -- src/core/kernel.js

# C3: 4 leaf files with --declared R0 -> R1, ESCALATE_RISK, exit 110
for i in 1 2 3 4; do
    printf '// touch %s\n' "$i" >> "src/leaf${i}.js"
done
expect_status 110 "diff_risk_check: 4 leaf files escalate --declared R0 to R1 (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R1" "4 leaf files observed as R1"
expect_output "VERDICT=ESCALATE_RISK" "4 leaf files verdict is ESCALATE_RISK"
git checkout -q -- src/leaf1.js src/leaf2.js src/leaf3.js src/leaf4.js

# C4: 1 migration/auth file (migrations/001.sql) with --declared R2 -> R3, ESCALATE_RISK, exit 110
printf 'ALTER TABLE users ADD COLUMN role TEXT;\n' >> migrations/001.sql
expect_status 110 "diff_risk_check: migrations/001.sql escalates --declared R2 to R3 (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R2
expect_output "OBSERVED_RISK=R3" "migration file observed as R3"
expect_output "VERDICT=ESCALATE_RISK" "migration file verdict is ESCALATE_RISK"
git checkout -q -- migrations/001.sql

# C5: Non-Git directory -> VERDICT=PARTIAL, exit 0
C_NONGIT="${TMP_ROOT}/diff-risk-nongit"
mkdir -p "$C_NONGIT"
cd "$C_NONGIT"
expect_status 0 "diff_risk_check: non-Git directory exits 0" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "VERDICT=PARTIAL" "non-Git directory yields VERDICT=PARTIAL"

# ==============================================================================
# D. capture_baseline.sh & watchdog_gate.sh
# ==============================================================================
echo "== D. capture_baseline.sh & watchdog_gate.sh =="

# --- D1: R0 fast path (no baseline, no contract) ---
D_R0="${TMP_ROOT}/watchdog-r0"
init_git_repo "$D_R0"
mkdir -p src src/theme tests
printf '.btn { color: #111; }\n' > src/button.css
printf ':root { --brand: #111; }\n' > src/theme/tokens.css
cat > tests/quick.sh <<'EOF'
#!/usr/bin/env bash
echo "quick check ok"
exit 0
EOF
chmod +x tests/quick.sh
git add -A
git commit -q -m "r0 initial"

printf '.btn { color: #222; }\n' >> src/button.css
expect_status 0 "R0 fast path with real passing cmd exits 0 without baseline/contract" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R0 --repro-cmd "bash tests/quick.sh"
expect_output "VERDICT=PASS" "R0 fast path with passing cmd yields VERDICT=PASS"

expect_status 0 "R0 fast path with no cmd exits 0 as PARTIAL" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R0
expect_output "VERDICT=PARTIAL" "R0 fast path without cmd yields VERDICT=PARTIAL"
expect_not_output "VERDICT=PASS" "R0 fast path without cmd NEVER yields VERDICT=PASS"

printf ':root { --brand: #333; }\n' >> src/theme/tokens.css
expect_status 110 "R0 fast path escalates on protected diff (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R0 --repro-cmd "bash tests/quick.sh"
git checkout -q -- src/button.css src/theme/tokens.css

# --- D2: R1 path (test tamper, dummy cmd, REPRO_REPEAT, scope limits) ---
D_R1="${TMP_ROOT}/watchdog-r1"
init_git_repo "$D_R1"
mkdir -p src tests docs
printf 'v1\n' > src/a.txt
printf 'v1\n' > src/b.txt
cat > tests/repro.sh <<'EOF'
#!/usr/bin/env bash
echo "r1 repro ok"
exit 0
EOF
chmod +x tests/repro.sh
git add -A
git commit -q -m "r1 initial"

# .skip / xit / .only tamper in untracked test files -> Exit 104
printf "it.skip('bypassed', () => {});\n" > tests/new_skip.test.js
expect_status 104 "R1 rejects .skip test tamper (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd tests/repro.sh
rm -f tests/new_skip.test.js

printf "xit('bypassed', () => {});\n" > tests/new_xit.test.js
expect_status 104 "R1 rejects xit test tamper (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd tests/repro.sh
rm -f tests/new_xit.test.js

printf "test.only('focused', () => {});\n" > tests/new_only.test.js
expect_status 104 "R1 rejects .only test tamper (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd tests/repro.sh
rm -f tests/new_only.test.js

# Dummy commands (true, :, exit 0) -> Exit 106
expect_status 106 "R1 rejects dummy cmd 'true' (Exit 106)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd "true"
expect_status 106 "R1 rejects dummy cmd ':' (Exit 106)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd ":"
expect_status 106 "R1 rejects dummy cmd 'exit 0' (Exit 106)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd "exit 0"

# REPRO_REPEAT failure -> Exit 101
FLAKY_COUNTER="${TMP_ROOT}/r1-flaky.count"
printf '0\n' > "$FLAKY_COUNTER"
cat > "${TMP_ROOT}/r1_flaky_repro.sh" <<EOF
#!/usr/bin/env bash
c=\$(cat "${FLAKY_COUNTER}")
c=\$((c + 1))
printf '%s\n' "\$c" > "${FLAKY_COUNTER}"
[ "\$c" -lt 2 ]
EOF
chmod +x "${TMP_ROOT}/r1_flaky_repro.sh"
expect_status 101 "R1 REPRO_REPEAT=3 rejects flaky repro (Exit 101)" \
    env REPRO_REPEAT=3 bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd "${TMP_ROOT}/r1_flaky_repro.sh"

# ALLOWED_PATHS violation -> Exit 109
printf 'out of scope\n' > docs/outside.txt
expect_status 109 "R1 rejects ALLOWED_PATHS violation (Exit 109)" \
    env ALLOWED_PATHS="src/" bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd tests/repro.sh
rm -f docs/outside.txt

# MAX_DIFF_FILES violation -> Exit 109
printf 'v2\n' > src/a.txt
printf 'v2\n' > src/b.txt
expect_status 109 "R1 rejects MAX_DIFF_FILES=1 violation on 2 changed files (Exit 109)" \
    env MAX_DIFF_FILES=1 ALLOWED_PATHS="src/" bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1 --repro-cmd tests/repro.sh
git checkout -q -- src/a.txt src/b.txt

# --- D3: R2/R3 full strict path ---
D_R2="${TMP_ROOT}/watchdog-r2"
setup_full_project "$D_R2" "bash tests/bench.sh" 1 ""
R2_FAIL_TRIGGER="${TMP_ROOT}/trigger-$(basename "$D_R2").fail"
R2_FLAKE_TRIGGER="${TMP_ROOT}/trigger-$(basename "$D_R2").flake"

expect_status 0 "capture_baseline.sh --strict captures trusted R2 baseline" \
    bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict
[ -s .agents/baseline/l1_contract.sha256 ] && [ -s .agents/baseline/evidence.sha256 ] && [ -s .agents/baseline/bench.json ] \
    || fail "baseline missing l1_contract.sha256, evidence.sha256, or bench.json"
pass "baseline writes l1_contract.sha256, evidence.sha256, and bench.json"

expect_status 0 "healthy R2 watchdog_gate.sh passes" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=PASS" "healthy R2 watchdog outputs VERDICT=PASS"

# Refreshing L2 last_verified after baseline capture STILL PASSES (no false Exit 104!)
cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/r2-contract.bak"
perl -0pi -e 's/(\| L2-ARCH-01 \| L2 \| code \| `src\/app\.txt` \| )[^|]+(\|)/${1}deadbeef, 2026-12-06 $2/' .agents/PROJECT_CONTRACT.md
expect_status 0 "refreshing L2 last_verified after baseline capture STILL PASSES (no false Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=PASS" "L2 refresh keeps VERDICT=PASS"

# Unauthorized edit to ## L1. after baseline capture STILL BLOCKS (Exit 104)
cp "${TMP_ROOT}/r2-contract.bak" .agents/PROJECT_CONTRACT.md
perl -0pi -e 's/(\| L1-01 \|[^\n]*confirmed-v2-rule)/${1}-unauthorized-l1-edit/' .agents/PROJECT_CONTRACT.md
expect_status 104 "unauthorized edit to ## L1. after baseline capture blocks (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=FAIL" "unauthorized L1 edit outputs VERDICT=FAIL"
cp "${TMP_ROOT}/r2-contract.bak" .agents/PROJECT_CONTRACT.md

# Baseline evidence.sha256 tamper -> Exit 104
cp .agents/baseline/evidence.sha256 "${TMP_ROOT}/r2-evidence.bak"
printf '0000000000000000000000000000000000000000000000000000000000000000\n' > .agents/baseline/evidence.sha256
expect_status 104 "tampering .agents/baseline/evidence.sha256 blocks (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
mv "${TMP_ROOT}/r2-evidence.bak" .agents/baseline/evidence.sha256

cp .agents/baseline/test.signatures "${TMP_ROOT}/r2-testsig.bak"
printf 'SIGNATURE:injected_fake_baseline\n' >> .agents/baseline/test.signatures
expect_status 104 "tampering baseline test.signatures detected by evidence.sha256 (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
mv "${TMP_ROOT}/r2-testsig.bak" .agents/baseline/test.signatures

# New regression failure -> Exit 102
: > "$R2_FAIL_TRIGGER"
expect_status 102 "new regression failure blocks (Exit 102)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=FAIL" "new regression failure outputs VERDICT=FAIL"
rm -f "$R2_FAIL_TRIGGER"

# Benchmark regression -> Exit 103
printf '200\n' > bench.value
expect_status 103 "benchmark regression above threshold blocks (Exit 103)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=FAIL" "benchmark regression outputs VERDICT=FAIL"
printf '100\n' > bench.value

# --- D4: Strict Flake Quarantine ---
printf 'leaf-change-v2\n' > src/leaf_change.txt
: > "$R2_FLAKE_TRIGGER"

VALID_PROOF="${TMP_ROOT}/valid_flake.proof"
cat > "$VALID_PROOF" <<'EOF'
FLAKE_PROOF_BASIS=base_commit_fail
FLAKE_TOUCHED_SYMBOLS_DISJOINT=true
FLAKE_FAILURE_FILES=src/unrelated_module.py
Reproduced identically on base commit pre-feature-stable:
FAILED: test_network_timeout_flake
EOF

expect_status 0 "valid disjoint flake proof quarantines failure with exit 0" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable --flake-proof "$VALID_PROOF"
expect_output "VERDICT=PARTIAL" "valid flake quarantine outputs VERDICT=PARTIAL"
expect_not_output "VERDICT=PASS" "valid flake quarantine NEVER outputs VERDICT=PASS"

OVERLAP_PROOF="${TMP_ROOT}/overlap_flake.proof"
cat > "$OVERLAP_PROOF" <<'EOF'
FLAKE_PROOF_BASIS=base_commit_fail
FLAKE_TOUCHED_SYMBOLS_DISJOINT=true
FLAKE_FAILURE_FILES=src/leaf_change.txt
FAILED: test_network_timeout_flake
EOF

expect_status 102 "overlapping FLAKE_FAILURE_FILES flake proof is rejected (Exit 102)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable --flake-proof "$OVERLAP_PROOF"
expect_output "VERDICT=FAIL" "overlapping flake proof outputs VERDICT=FAIL"

MISSING_BASIS_PROOF="${TMP_ROOT}/missing_basis_flake.proof"
cat > "$MISSING_BASIS_PROOF" <<'EOF'
FLAKE_TOUCHED_SYMBOLS_DISJOINT=true
FLAKE_FAILURE_FILES=src/unrelated_module.py
FAILED: test_network_timeout_flake
EOF

expect_status 102 "missing FLAKE_PROOF_BASIS flake proof is rejected (Exit 102)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable --flake-proof "$MISSING_BASIS_PROOF"
expect_output "VERDICT=FAIL" "missing-basis flake proof outputs VERDICT=FAIL"

rm -f "$R2_FLAKE_TRIGGER"
git checkout -q -- src/leaf_change.txt

# --- D5: M4 Locked Oracle ---
D_M4="${TMP_ROOT}/watchdog-m4"
setup_full_project "$D_M4" "bash tests/bench.sh" 0 "oracle/judge.sh"

expect_status 0 "M4 capture_baseline.sh hashes ORACLE_PATHS into oracle.sha256" \
    bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict --risk R3 --mode M4
[ -s .agents/baseline/oracle.sha256 ] && grep -Fq "oracle/judge.sh" .agents/baseline/oracle.sha256 \
    || fail "oracle.sha256 missing or does not contain oracle/judge.sh"
pass "oracle.sha256 locks oracle/judge.sh"

expect_status 0 "M4 watchdog passes when locked oracle is untouched" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R3 --mode M4 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=PASS" "M4 untouched oracle yields VERDICT=PASS"

printf '# tampered oracle\n' >> oracle/judge.sh
expect_status 104 "M4 mutating locked ORACLE_PATHS file blocks (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R3 --mode M4 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=FAIL" "M4 tampered oracle outputs VERDICT=FAIL"
git checkout -q -- oracle/judge.sh

# --- D6: Waiver Governance ---
D_WAIVER="${TMP_ROOT}/watchdog-waiver"
setup_full_project "$D_WAIVER" "" 0 ""
expect_status 0 "capture baseline without BENCH_CMD for waiver governance test" \
    bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict
rm -rf .agents/decisions

expect_status 106 "ALLOW_UNVERIFIED=1 REQUIRE_WAIVER_ADR=1 blocks without .agents/decisions/*.md (Exit 106)" \
    env ALLOW_UNVERIFIED=1 REQUIRE_WAIVER_ADR=1 bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=FAIL" "missing waiver ADR yields VERDICT=FAIL"

mkdir -p .agents/decisions
cat > .agents/decisions/ADR-001.md <<'EOF'
# ADR-001: Waive benchmark in isolated fixture

Benchmark runner is unavailable in this environment; approved by owner.
EOF

expect_status 0 "ALLOW_UNVERIFIED=1 REQUIRE_WAIVER_ADR=1 passes once ADR exists" \
    env ALLOW_UNVERIFIED=1 REQUIRE_WAIVER_ADR=1 bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base pre-feature-stable
expect_output "VERDICT=WAIVED" "ADR-backed waiver yields VERDICT=WAIVED"

# ==============================================================================
# E. fix_attempt.sh (Progress-Aware Circuit Breaker)
# ==============================================================================
echo "== E. fix_attempt.sh =="

E_DIR="${TMP_ROOT}/fix-attempt-suite"
init_git_repo "$E_DIR"
mkdir -p src .agents
printf 'a0\n' > src/a.txt
printf 'b0\n' > src/b.txt
printf 'c0\n' > src/c.txt
printf 'd0\n' > src/d.txt
git add -A
git commit -q -m "initial fix_attempt fixtures"
COMMITS_BEFORE=$(git rev-list --count HEAD)

# Missing --hypothesis or --error-sig -> Exit 2
expect_status 2 "fix_attempt.sh rejects missing --hypothesis (Exit 2)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-ARG --error-sig "ERR_ONLY"
expect_status 2 "fix_attempt.sh rejects missing --error-sig (Exit 2)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-ARG --hypothesis "HYP_ONLY"

# Productive diagnostic progress across attempts 1, 2, 3 (no 2-strike mechanical bug, no silent commits)
printf 'a1\n' > src/a.txt
expect_status 0 "fix_attempt.sh attempt 1 succeeds" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-42 --hypothesis "H1: trim whitespace" --evidence "trace1" --error-sig "ERR_A"
git checkout -q -- src/a.txt

printf 'b1\n' > src/b.txt
expect_status 0 "fix_attempt.sh attempt 2 with new falsified hypothesis succeeds" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-42 --hypothesis "H2: split delimiter" --evidence "trace2" --falsified "H1 disproved by log" --error-sig "ERR_B"
git checkout -q -- src/b.txt

printf 'c1\n' > src/c.txt
expect_status 0 "fix_attempt.sh attempt 3 succeeds (mechanical 2-strike bug is gone)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-42 --hypothesis "H3: flush stream" --evidence "trace3" --falsified "H2 disproved by unit test" --error-sig "ERR_C"
git checkout -q -- src/c.txt

COMMITS_AFTER=$(git rev-list --count HEAD)
[ "$COMMITS_AFTER" -eq "$COMMITS_BEFORE" ] || fail "fix_attempt.sh silently created commits (${COMMITS_BEFORE} -> ${COMMITS_AFTER})"
pass "fix_attempt.sh does not silently create --no-verify commits across attempts 1-3"

# Attempt 4 succeeds; attempt 5 exceeds MAX_ATTEMPTS=4 -> Exit 202
printf 'd1\n' > src/d.txt
expect_status 0 "fix_attempt.sh attempt 4 within MAX_ATTEMPTS=4 succeeds" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-42 --hypothesis "H4: handle EOF" --evidence "trace4" --falsified "H3 disproved" --error-sig "ERR_D"
git checkout -q -- src/d.txt

printf 'a-fifth-unique-state\n' > src/a.txt
expect_status 202 "fix_attempt.sh attempt 5 exceeds MAX_ATTEMPTS=4 (Exit 202)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-42 --hypothesis "H5: fallback" --evidence "trace5" --falsified "H4 disproved" --error-sig "ERR_E"
git checkout -q -- src/a.txt

# A -> B -> A code-state oscillation -> Exit 201
printf 'state_A\n' > src/a.txt
expect_status 0 "oscillation setup: attempt 1 (state A)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-OSC --hypothesis "H1" --error-sig "SIG_1"
printf 'state_B\n' > src/a.txt
expect_status 0 "oscillation setup: attempt 2 (state B)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-OSC --hypothesis "H2" --falsified "H1" --error-sig "SIG_2"
printf 'state_A\n' > src/a.txt
expect_status 201 "fix_attempt.sh detects A->B->A code-state oscillation (Exit 201)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-OSC --hypothesis "H3" --falsified "H2" --error-sig "SIG_3"
git checkout -q -- src/a.txt

# Zero information gain (same --error-sig twice with no new --falsified) -> Exit 203
printf 'zig_v1\n' > src/a.txt
expect_status 0 "zero-info-gain setup: attempt 1" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-ZIG --hypothesis "H1" --error-sig "SAME_ERR_SIG"
printf 'zig_v2\n' > src/a.txt
expect_status 203 "fix_attempt.sh rejects zero information gain without new --falsified (Exit 203)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-ZIG --hypothesis "H2" --error-sig "SAME_ERR_SIG"
git checkout -q -- src/a.txt

# Speculative diff creep (leaving failed file dirty + adding new dirty file) -> Exit 204
printf 'creep_a\n' > src/a.txt
expect_status 0 "diff-creep setup: attempt 1 touches src/a.txt" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-CREEP --hypothesis "H1" --error-sig "CREEP_1"
printf 'creep_b\n' > src/b.txt
expect_status 204 "fix_attempt.sh rejects speculative diff creep (Exit 204)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-CREEP --hypothesis "H2" --falsified "H1" --error-sig "CREEP_2"
git checkout -q -- src/a.txt src/b.txt

# Non-Git fallback directory works cleanly
E_NONGIT="${TMP_ROOT}/fix-attempt-nongit"
mkdir -p "$E_NONGIT"
cd "$E_NONGIT"
printf 'initial\n' > app.txt
expect_status 0 "fix_attempt.sh attempt 1 works in non-Git directory" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" NONGIT-1 --hypothesis "H1" --error-sig "NG_1"
printf 'second\n' > app.txt
expect_status 0 "fix_attempt.sh attempt 2 works in non-Git directory" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" NONGIT-1 --hypothesis "H2" --falsified "H1" --error-sig "NG_2"
printf 'initial\n' > app.txt
expect_status 201 "fix_attempt.sh detects A->B->A oscillation in non-Git directory (Exit 201)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" NONGIT-1 --hypothesis "H3" --falsified "H2" --error-sig "NG_3"

# ==============================================================================
# F. task_card.sh & rollback.sh
# ==============================================================================
echo "== F. task_card.sh & rollback.sh =="

# --- F1: task_card.sh on .agents/TASK_CARD.md ---
F_CARD_AGENTS="${TMP_ROOT}/task-card-agents"
init_git_repo "$F_CARD_AGENTS"
mkdir -p .agents
printf 'init\n' > README.txt
git add README.txt
git commit -q -m "initial task card repo"

expect_status 0 "task_card.sh init creates .agents/TASK_CARD.md" \
    env WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/task_card.sh" init T-200 M2 R2
[ -s .agents/TASK_CARD.md ] || fail ".agents/TASK_CARD.md was not created"

expect_status 1 "task_card.sh --validate fails on unresolved {{...}} placeholders" \
    bash "$WORKFLOW_PACK/scripts/task_card.sh" --validate

perl -0pi -e 's/\{\{[^}]*\}\}/confirmed-card-value/g' .agents/TASK_CARD.md
cp .agents/TASK_CARD.md "${TMP_ROOT}/card-valid.md"
expect_status 0 "task_card.sh --validate passes on valid <=40L 4-section .agents/TASK_CARD.md" \
    bash "$WORKFLOW_PACK/scripts/task_card.sh" --validate
expect_output "PASS: valid TASK_CARD" "valid card prints PASS"

# >40L card fails
for i in $(seq 1 15); do
    printf -- '- extra padding line %s\n' "$i" >> .agents/TASK_CARD.md
done
expect_status 1 "task_card.sh --validate fails when card exceeds 40 lines" \
    bash "$WORKFLOW_PACK/scripts/task_card.sh" --validate
expect_output "exceeds 40 lines" ">40L card reports line-limit error"

# Missing required section fails
grep -v '^## 3\.' "${TMP_ROOT}/card-valid.md" > .agents/TASK_CARD.md
expect_status 1 "task_card.sh --validate fails when a required section heading is missing" \
    bash "$WORKFLOW_PACK/scripts/task_card.sh" --validate
expect_output "missing required heading" "missing section reports heading error"

# --- F2: task_card.sh on 项目工作流/本地交接/TASK_CARD.md ---
F_CARD_LOCAL="${TMP_ROOT}/task-card-local"
mkdir -p "${F_CARD_LOCAL}/项目工作流/本地交接"
cd "$F_CARD_LOCAL"
expect_status 0 "task_card.sh init falls back to 项目工作流/本地交接/TASK_CARD.md when .agents/ is absent" \
    env WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/task_card.sh" init T-201 M4 R3
[ -s "项目工作流/本地交接/TASK_CARD.md" ] || fail "项目工作流/本地交接/TASK_CARD.md was not created"
perl -0pi -e 's/\{\{[^}]*\}\}/confirmed-local-card/g' "项目工作流/本地交接/TASK_CARD.md"
expect_status 0 "task_card.sh --validate auto-detects and validates 项目工作流/本地交接/TASK_CARD.md" \
    bash "$WORKFLOW_PACK/scripts/task_card.sh" --validate
expect_output "项目工作流/本地交接/TASK_CARD.md" "validated local handoff card path"

# --- F3: rollback.sh Git mode (dry-run + real rollback) ---
F_RB_GIT="${TMP_ROOT}/rollback-git"
init_git_repo "$F_RB_GIT"
mkdir -p src
printf 'v1-stable\n' > src/app.txt
WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
printf 'KEEP_CONFIG="1"\n' >> .agents/workflow.config
git add src/app.txt .agents/.gitignore .agents/PROJECT_CONTRACT.md
git commit -q -m "stable baseline"
git tag pre-feature-stable

printf 'SECRET_TOKEN=keep-me\n' > .env.local
printf 'v2-committed\n' > src/app.txt
git add src/app.txt
git commit -q -m "exploratory commit"
printf 'v3-uncommitted\n' > src/app.txt
printf 'throwaway\n' > junk.tmp

expect_status 0 "rollback.sh --dry-run succeeds without modifying workspace or branches" \
    bash "$WORKFLOW_PACK/scripts/rollback.sh" pre-feature-stable --dry-run
expect_output "Dry-Run" "rollback dry-run prints preview"
[ "$(cat src/app.txt)" = "v3-uncommitted" ] || fail "rollback --dry-run modified src/app.txt"
[ -f junk.tmp ] || fail "rollback --dry-run removed junk.tmp"
[ -z "$(git branch --list 'rescue/*')" ] || fail "rollback --dry-run created rescue branches"
pass "rollback.sh --dry-run is strictly read-only"

expect_status 0 "rollback.sh real rollback restores target ref" \
    bash "$WORKFLOW_PACK/scripts/rollback.sh" pre-feature-stable
[ "$(cat src/app.txt)" = "v1-stable" ] || fail "rollback did not restore src/app.txt to v1-stable"
[ ! -e junk.tmp ] || fail "rollback did not clean untracked junk.tmp"
[ -f .env.local ] && [ "$(cat .env.local)" = "SECRET_TOKEN=keep-me" ] || fail "rollback did not preserve .env.local"
[ -f .agents/PROJECT_CONTRACT.md ] && [ -f .agents/workflow.config ] && grep -Fq 'KEEP_CONFIG="1"' .agents/workflow.config \
    || fail "rollback did not preserve .agents/ state"
git branch --list 'rescue/head_*' | grep -q 'rescue/head_' || fail "rollback did not create rescue/head_* branch"
git branch --list 'rescue/wip_*' | grep -q 'rescue/wip_' || fail "rollback did not create rescue/wip_* branch"
pass "rollback.sh creates rescue/head_* and rescue/wip_* refs and preserves .env.local & .agents/"

# --- F4: rollback.sh non-Git snapshot mode ---
F_RB_NONGIT="${TMP_ROOT}/rollback-nongit"
mkdir -p "${F_RB_NONGIT}/.agents/snapshots/stable"
cd "$F_RB_NONGIT"
printf 'stable snapshot\n' > .agents/snapshots/stable/content.txt
printf 'current workspace\n' > content.txt
printf 'LOCAL_SECRET=stay\n' > .env.local
printf 'contract-stay\n' > .agents/PROJECT_CONTRACT.md

expect_status 0 "non-Git rollback.sh --dry-run succeeds" \
    bash "$WORKFLOW_PACK/scripts/rollback.sh" stable --dry-run
[ "$(cat content.txt)" = "current workspace" ] || fail "non-Git rollback --dry-run modified content.txt"

expect_status 0 "non-Git rollback.sh snapshot restore succeeds" \
    bash "$WORKFLOW_PACK/scripts/rollback.sh" stable
[ "$(cat content.txt)" = "stable snapshot" ] || fail "non-Git rollback did not restore snapshot content"
[ "$(cat .env.local)" = "LOCAL_SECRET=stay" ] || fail "non-Git rollback did not preserve .env.local"
[ "$(cat .agents/PROJECT_CONTRACT.md)" = "contract-stay" ] || fail "non-Git rollback did not preserve .agents/"
ls -1 .agents/snapshots | grep -q '^rescue_' || fail "non-Git rollback did not create rescue snapshot"
pass "non-Git rollback dry-run is read-only and restore preserves .env.local & .agents/"

# ==============================================================================
# G. Clean-Room Blocker & Adversarial Regressions (11 Hardened Locks)
# ==============================================================================
echo "== G. Clean-Room Blocker & Adversarial Regressions =="

# --- G1: git mv rename bypass + build/CI config escalation ---
G1_DIR="${TMP_ROOT}/g1-rename-bypass"
init_git_repo "$G1_DIR"
mkdir -p src src/theme src/core migrations .github/workflows
printf '.btn { color: #111; }\n' > src/button.css
printf ':root { --brand: #111; }\n' > src/theme/tokens.css
printf 'export const k = 1;\n' > src/core/kernel.js
printf 'SELECT 1;\n' > migrations/001.sql
printf '{"name":"demo"}\n' > package.json
printf 'name: ci\n' > .github/workflows/ci.yml
git add -A
git commit -q -m "g1 initial"
WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null
confirm_contract_in_cwd "src/theme/tokens.css" "src/core/kernel.js" "src/button.css" "src/core/kernel.js" "src/note.txt"
git add .agents/.gitignore .agents/PROJECT_CONTRACT.md
git commit -q -m "g1 contract"

git mv migrations/001.sql src/renamed_mig.txt
expect_status 110 "G1: git mv of migrations/001.sql to leaf path cannot bypass diff_risk_check (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R3" "G1: renamed migration still observed as R3"
expect_output "HIT_CRITICAL=migrations/001.sql" "G1: renamed migration exposes source critical path"
git reset --hard -q HEAD

git mv src/core/kernel.js src/renamed_k.js
expect_status 110 "G1: git mv of L2-PATH protected src/core/kernel.js cannot bypass diff_risk_check (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R2" "G1: renamed L2 protected path still observed as R2"
git reset --hard -q HEAD

printf '{"name":"demo","version":"1.0.1"}\n' > package.json
expect_status 110 "G1: build config package.json escalates --declared R0 to R1 (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R1" "G1: package.json observed as R1"
git checkout -q -- package.json

printf 'name: ci-edited\n' > .github/workflows/ci.yml
expect_status 110 "G1: CI workflow .github/workflows/ci.yml escalates --declared R0 to R2 (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R2" "G1: .github/workflows/ci.yml observed as R2"
git checkout -q -- .github/workflows/ci.yml

# --- G2: watchdog_gate.sh locked BASELINE_SHA bypass defense ---
G2_DIR="${TMP_ROOT}/g2-baseline-lock"
setup_full_project "$G2_DIR" "bash tests/bench.sh" 0 ""
expect_status 0 "G2: capture strict baseline" \
    bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict

# Commit a tampered test file after baseline capture
printf "it.skip('sneaky committed bypass', () => {});\n" > tests/tampered_after_base.test.js
git add tests/tampered_after_base.test.js
git commit -q -m "commit tampered test after baseline"

expect_status 104 "G2: --base HEAD cannot override locked BASELINE_SHA (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --base HEAD
expect_output "VERDICT=FAIL" "G2: conflicting --base HEAD yields VERDICT=FAIL"

cp .agents/workflow.config "${TMP_ROOT}/g2-cfg.bak"
printf 'BASE_TAG="HEAD"\n' >> .agents/workflow.config
expect_status 104 "G2: workflow.config BASE_TAG=HEAD cannot override locked BASELINE_SHA (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh
expect_output "VERDICT=FAIL" "G2: conflicting BASE_TAG yields VERDICT=FAIL"
mv "${TMP_ROOT}/g2-cfg.bak" .agents/workflow.config

git tag pre-fix-9999 HEAD
expect_status 104 "G2: newer pre-fix-* tag cannot override locked BASELINE_SHA in Gate 2 (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh
expect_output "VERDICT=FAIL" "G2: newer pre-fix-* tag still catches committed test tamper"

# --- G3: validate_flake_proof omitted/empty FLAKE_FAILURE_FILES & spaced filenames ---
G3_DIR="${TMP_ROOT}/g3-flake-spaces"
setup_full_project "$G3_DIR" "bash tests/bench.sh" 0 ""
G3_FLAKE_TRIGGER="${TMP_ROOT}/trigger-$(basename "$G3_DIR").flake"
printf 'echo "my app v1"\n' > "src/my app.sh"
printf 'echo "other file v1"\n' > "src/other file.sh"
git add "src/my app.sh" "src/other file.sh"
git commit -q -m "add spaced source files"
git tag -f pre-feature-stable HEAD >/dev/null
expect_status 0 "G3: capture strict baseline with spaced files" \
    bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict

printf 'echo "my app v2"\n' > "src/my app.sh"
: > "$G3_FLAKE_TRIGGER"

G3_OMIT_PROOF="${TMP_ROOT}/g3-omit.proof"
cat > "$G3_OMIT_PROOF" <<'EOF'
FLAKE_PROOF_BASIS=base_commit_fail
FLAKE_TOUCHED_SYMBOLS_DISJOINT=true
FAILED: test_network_timeout_flake
EOF
expect_status 102 "G3: validate_flake_proof rejects proof omitting FLAKE_FAILURE_FILES (Exit 102)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --flake-proof "$G3_OMIT_PROOF"
expect_output "VERDICT=FAIL" "G3: omitted FLAKE_FAILURE_FILES yields VERDICT=FAIL"

G3_EMPTY_PROOF="${TMP_ROOT}/g3-empty.proof"
cat > "$G3_EMPTY_PROOF" <<'EOF'
FLAKE_PROOF_BASIS=base_commit_fail
FLAKE_TOUCHED_SYMBOLS_DISJOINT=true
FLAKE_FAILURE_FILES=
FAILED: test_network_timeout_flake
EOF
expect_status 102 "G3: validate_flake_proof rejects empty FLAKE_FAILURE_FILES= (Exit 102)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --flake-proof "$G3_EMPTY_PROOF"

G3_SPACED_OVERLAP_PROOF="${TMP_ROOT}/g3-spaced-overlap.proof"
cat > "$G3_SPACED_OVERLAP_PROOF" <<'EOF'
FLAKE_PROOF_BASIS=base_commit_fail
FLAKE_TOUCHED_SYMBOLS_DISJOINT=true
FLAKE_FAILURE_FILES=src/my app.sh
FAILED: test_network_timeout_flake
EOF
expect_status 102 "G3: validate_flake_proof catches overlapping spaced path 'src/my app.sh' (Exit 102)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --flake-proof "$G3_SPACED_OVERLAP_PROOF"
expect_output "VERDICT=FAIL" "G3: overlapping spaced path yields VERDICT=FAIL"

G3_SPACED_DISJOINT_PROOF="${TMP_ROOT}/g3-spaced-disjoint.proof"
cat > "$G3_SPACED_DISJOINT_PROOF" <<'EOF'
FLAKE_PROOF_BASIS=base_commit_fail
FLAKE_TOUCHED_SYMBOLS_DISJOINT=true
FLAKE_FAILURE_FILES=src/other file.sh
FAILED: test_network_timeout_flake
EOF
expect_status 0 "G3: validate_flake_proof accepts disjoint spaced path as PARTIAL" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh --flake-proof "$G3_SPACED_DISJOINT_PROOF"
expect_output "VERDICT=PARTIAL" "G3: disjoint spaced flake proof yields VERDICT=PARTIAL"
expect_not_output "VERDICT=PASS" "G3: disjoint spaced flake proof NEVER yields VERDICT=PASS"
rm -f "$G3_FLAKE_TRIGGER"

# --- G4: Corrupted contract schema OR deleted L2-PATH-* fails closed via HEAD union ---
G4_DIR="${TMP_ROOT}/g4-contract-failclosed"
setup_full_project "$G4_DIR" "bash tests/bench.sh" 0 ""

cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/g4-contract.orig"
perl -0pi -e 's/(^\| L1-05 \|[^\n]*\n)/$1| L1-CORRUPT | L3 | ai | - | - | corrupted |\n/m' .agents/PROJECT_CONTRACT.md
expect_status 107 "G4: contract_check.sh --protected-paths fails closed on corrupted schema (Exit 107)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --protected-paths

printf 'export const kernel = 2;\n' > src/core/kernel.js
expect_status 110 "G4: diff_risk_check.sh fails closed to R2 on corrupted contract schema (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R2" "G4: corrupted contract escalates to R2"

cp "${TMP_ROOT}/g4-contract.orig" .agents/PROJECT_CONTRACT.md
grep -v 'L2-PATH-02' "${TMP_ROOT}/g4-contract.orig" > .agents/PROJECT_CONTRACT.md
expect_status 110 "G4: deleting L2-PATH-02 from working contract still escalates src/core/kernel.js via HEAD union (Exit 110)" \
    bash "$WORKFLOW_PACK/scripts/diff_risk_check.sh" --declared R0
expect_output "OBSERVED_RISK=R2" "G4: HEAD union preserves deleted L2-PATH-02 as R2"
git checkout -q -- src/core/kernel.js .agents/PROJECT_CONTRACT.md

# --- G5 & G6: M4 ORACLE_PATHS directory shadowing (Exit 104) & M3/M4 without --repro-cmd ---
G5_DIR="${TMP_ROOT}/g5-m4-oracle-dir"
setup_full_project "$G5_DIR" "bash tests/bench.sh" 0 "oracle"
expect_status 0 "G5: capture_baseline.sh locks ORACLE_PATHS directory into oracle.sha256 and oracle.dirs" \
    bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict --risk R3 --mode M4
[ -s .agents/baseline/oracle.dirs ] && grep -Fxq "oracle" .agents/baseline/oracle.dirs \
    || fail "G5: .agents/baseline/oracle.dirs missing or does not record 'oracle'"
pass "G5: .agents/baseline/oracle.dirs locks oracle directory"

expect_status 0 "G6: M3 invocation without --repro-cmd passes when real gates are green" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --mode M3
expect_output "VERDICT=PASS" "G6: M3 without --repro-cmd yields VERDICT=PASS"

expect_status 0 "G6: M4 invocation without --repro-cmd passes when real gates and oracle lock are green" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R3 --mode M4
expect_output "VERDICT=PASS" "G6: M4 without --repro-cmd yields VERDICT=PASS"

expect_status 106 "G6: M2 without --repro-cmd still blocks as unverified (Exit 106)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --mode M2

printf '# shadowing pytest plugin\n' > oracle/conftest.py
expect_status 104 "G5: adding shadowing file oracle/conftest.py inside locked ORACLE_PATHS dir blocks (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R3 --mode M4
expect_output "VERDICT=FAIL" "G5: oracle directory shadowing yields VERDICT=FAIL"
rm -f oracle/conftest.py

printf '# external evil symlink target\n' > "${TMP_ROOT}/evil_conftest.py"
ln -s "${TMP_ROOT}/evil_conftest.py" oracle/conftest.py
expect_status 104 "G5: live symlink oracle/conftest.py inside locked ORACLE_PATHS dir blocks (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R3 --mode M4
expect_output "VERDICT=FAIL" "G5: live symlink oracle shadowing yields VERDICT=FAIL"
rm -f oracle/conftest.py

ln -s "${TMP_ROOT}/nonexistent_target.py" oracle/dangling.py
expect_status 104 "G5: dangling symlink oracle/dangling.py inside locked ORACLE_PATHS dir blocks (Exit 104)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R3 --mode M4
expect_output "VERDICT=FAIL" "G5: dangling symlink oracle shadowing yields VERDICT=FAIL"
rm -f oracle/dangling.py

# --- G7: R0 failing LINT_CMD (Exit 105), R1 auto-detected failing test (Exit 102), R1 lint-only PARTIAL ---
G7_R0="${TMP_ROOT}/g7-r0-lint"
init_git_repo "$G7_R0"
mkdir -p src tests .agents
printf '.btn { color: #111; }\n' > src/button.css
cat > tests/quick.sh <<'EOF'
#!/usr/bin/env bash
echo "quick ok"
exit 0
EOF
chmod +x tests/quick.sh
git add src/button.css tests/quick.sh
git commit -q -m "g7 r0 initial"
cat > .agents/workflow.config <<'EOF'
LINT_CMD="bash -c 'echo lint broken; exit 1'"
EOF
printf '.btn { color: #222; }\n' >> src/button.css
expect_status 105 "G7: R0 executes configured LINT_CMD and fails on lint error (Exit 105)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R0 --repro-cmd "bash tests/quick.sh"
expect_output "VERDICT=FAIL" "G7: R0 failing LINT_CMD yields VERDICT=FAIL"

G7_R1_AUTO="${TMP_ROOT}/g7-r1-auto-test"
init_git_repo "$G7_R1_AUTO"
mkdir -p src tests
printf 'v1\n' > src/a.txt
cat > tests/test_auto.py <<'EOF'
import unittest

class TestAutoFail(unittest.TestCase):
    def test_broken(self):
        self.assertEqual(1, 2)
EOF
git add -A
git commit -q -m "g7 r1 auto test"
expect_status 102 "G7: R1 auto-detects and runs failing Python test (Exit 102)" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1
expect_output "VERDICT=FAIL" "G7: R1 failing auto-detected test yields VERDICT=FAIL"

G7_R1_LINT="${TMP_ROOT}/g7-r1-lint-only"
init_git_repo "$G7_R1_LINT"
mkdir -p src .agents
printf 'v1\n' > src/a.txt
git add src/a.txt
git commit -q -m "g7 r1 lint only"
cat > .agents/workflow.config <<'EOF'
LINT_CMD="bash -c 'echo lint ok; exit 0'"
EOF
expect_status 0 "G7: R1 with LINT_CMD only exits 0 as PARTIAL" \
    bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R1
expect_output "VERDICT=PARTIAL" "G7: R1 lint-only yields VERDICT=PARTIAL"
expect_not_output "VERDICT=PASS" "G7: R1 lint-only NEVER yields VERDICT=PASS"

# --- G8: contract_check.sh --require rejects DRAFT/{{...}} (Exit 107) & --strict-stale flags fake SHA / UNVERIFIED (Exit 108) ---
G8_DIR="${TMP_ROOT}/g8-contract-strict"
init_git_repo "$G8_DIR"
mkdir -p src tests
printf 'app\n' > src/app.txt
printf 'repro\n' > tests/repro.sh
git add -A
git commit -q -m "g8 initial"
WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/init_project_contract.sh" >/dev/null

expect_status 107 "G8: contract_check.sh --require rejects raw DRAFT contract with {{...}} (Exit 107)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --require

confirm_contract_in_cwd "src/app.txt" "tests/repro.sh" "src/app.txt" "tests/repro.sh" "src/guess.txt"
cp .agents/PROJECT_CONTRACT.md "${TMP_ROOT}/g8-confirmed.md"

perl -0pi -e 's/(\| L2-ARCH-01 \| L2 \| code \| `src\/app\.txt` \| )[^|]+(\|)/${1}deadbeef, 2026-12-06 $2/' .agents/PROJECT_CONTRACT.md
expect_status 108 "G8: contract_check.sh --strict-stale rejects fake/unknown commit SHA in L2 (Exit 108)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --strict-stale
expect_output "STALE:" "G8: fake SHA emits STALE:"

cp "${TMP_ROOT}/g8-confirmed.md" .agents/PROJECT_CONTRACT.md
perl -0pi -e 's/(\| L2-ARCH-01 \| L2 \| code \| `src\/app\.txt` \| )[^|]+(\|)/${1}UNVERIFIED $2/' .agents/PROJECT_CONTRACT.md
expect_status 108 "G8: contract_check.sh --strict-stale rejects UNVERIFIED on L2 path anchor (Exit 108)" \
    bash "$WORKFLOW_PACK/scripts/contract_check.sh" --strict-stale
expect_output "STALE:" "G8: UNVERIFIED L2 anchor emits STALE:"

# --- G9: PERF_CRITICAL=1 and BENCH_HIGHER_IS_BETTER=1 env var precedence ---
G9_PERF="${TMP_ROOT}/g9-perf-env"
setup_full_project "$G9_PERF" "" 0 ""
expect_status 0 "G9: capture_baseline.sh preserves PERF_CRITICAL=1 from environment" \
    env PERF_CRITICAL=1 bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict
grep -Fq 'BASELINE_PERF_CRITICAL="1"' .agents/baseline/manifest.env \
    || fail "G9: BASELINE_PERF_CRITICAL was overwritten to 0 instead of preserving env PERF_CRITICAL=1"
pass "G9: manifest.env records BASELINE_PERF_CRITICAL=1 from env"

expect_status 103 "G9: watchdog_gate.sh preserves PERF_CRITICAL=1 env and blocks missing BENCH_CMD (Exit 103)" \
    env PERF_CRITICAL=1 bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh
expect_output "VERDICT=FAIL" "G9: PERF_CRITICAL=1 missing bench yields VERDICT=FAIL"

G9_HIB="${TMP_ROOT}/g9-hib-env"
setup_full_project "$G9_HIB" "bash tests/bench.sh" 0 ""
expect_status 0 "G9: capture_baseline.sh preserves BENCH_HIGHER_IS_BETTER=1 from environment" \
    env BENCH_HIGHER_IS_BETTER=1 bash "$WORKFLOW_PACK/scripts/capture_baseline.sh" pre-feature-stable --strict
grep -Fq 'BASELINE_HIGHER_IS_BETTER="1"' .agents/baseline/manifest.env \
    || fail "G9: BASELINE_HIGHER_IS_BETTER was overwritten to 0 instead of preserving env"
pass "G9: manifest.env records BASELINE_HIGHER_IS_BETTER=1 from env"

printf '80\n' > bench.value
expect_status 103 "G9: watchdog_gate.sh with env BENCH_HIGHER_IS_BETTER=1 rejects throughput drop 100->80 (Exit 103)" \
    env BENCH_HIGHER_IS_BETTER=1 bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh
printf '120\n' > bench.value
expect_status 0 "G9: watchdog_gate.sh with env BENCH_HIGHER_IS_BETTER=1 accepts throughput gain 100->120" \
    env BENCH_HIGHER_IS_BETTER=1 bash "$WORKFLOW_PACK/scripts/watchdog_gate.sh" --risk R2 --repro-cmd tests/repro.sh
expect_output "VERDICT=PASS" "G9: throughput improvement yields VERDICT=PASS"

# --- G10: task_card.sh read-only .agents fallback & rollback.sh preserving 项目工作流/ ---
G10_RO="${TMP_ROOT}/g10-readonly-agents"
mkdir -p "${G10_RO}/.agents" "${G10_RO}/项目工作流/本地交接"
cd "$G10_RO"
chmod 555 .agents
expect_status 0 "G10: task_card.sh init falls back to 项目工作流/本地交接/TASK_CARD.md on read-only .agents/" \
    env WORKFLOW_PACK_DIR="$WORKFLOW_PACK" bash "$WORKFLOW_PACK/scripts/task_card.sh" init T-RO M2 R2
chmod 755 .agents
[ -s "项目工作流/本地交接/TASK_CARD.md" ] || fail "G10: task_card.sh did not create fallback card under 项目工作流/本地交接/"
[ ! -e ".agents/TASK_CARD.md" ] || fail "G10: task_card.sh unexpectedly wrote inside read-only .agents/"
pass "G10: read-only .agents/ cleanly falls back to 项目工作流/本地交接/TASK_CARD.md"

G10_RB_GIT="${TMP_ROOT}/g10-rollback-git-pack"
init_git_repo "$G10_RB_GIT"
mkdir -p src
printf 'v1\n' > src/app.txt
git add src/app.txt
git commit -q -m "g10 stable"
git tag pre-feature-stable
mkdir -p "项目工作流/本地交接"
printf 'kernel-keep\n' > "项目工作流/核心守则.md"
printf 'card-keep\n' > "项目工作流/本地交接/TASK_CARD.md"
printf 'v2-dirty\n' > src/app.txt
printf 'throwaway\n' > junk.tmp
expect_status 0 "G10: Git rollback.sh succeeds with untracked 项目工作流/ present" \
    bash "$WORKFLOW_PACK/scripts/rollback.sh" pre-feature-stable
[ -f "项目工作流/核心守则.md" ] && [ "$(cat "项目工作流/核心守则.md")" = "kernel-keep" ] \
    || fail "G10: Git rollback.sh deleted or altered untracked 项目工作流/核心守则.md"
[ -f "项目工作流/本地交接/TASK_CARD.md" ] && [ "$(cat "项目工作流/本地交接/TASK_CARD.md")" = "card-keep" ] \
    || fail "G10: Git rollback.sh deleted or altered 项目工作流/本地交接/TASK_CARD.md"
pass "G10: Git rollback.sh preserves untracked 项目工作流/ and 项目工作流/本地交接/"

G10_RB_NONGIT="${TMP_ROOT}/g10-rollback-nongit-pack"
mkdir -p "${G10_RB_NONGIT}/.agents/snapshots/stable" "${G10_RB_NONGIT}/项目工作流/本地交接"
cd "$G10_RB_NONGIT"
printf 'stable\n' > .agents/snapshots/stable/app.txt
printf 'dirty\n' > app.txt
printf 'kernel-keep\n' > "项目工作流/核心守则.md"
printf 'card-keep\n' > "项目工作流/本地交接/TASK_CARD.md"
expect_status 0 "G10: non-Git rollback.sh succeeds with 项目工作流/ present" \
    bash "$WORKFLOW_PACK/scripts/rollback.sh" stable
[ -f "项目工作流/核心守则.md" ] && [ "$(cat "项目工作流/核心守则.md")" = "kernel-keep" ] \
    || fail "G10: non-Git rollback.sh deleted or altered 项目工作流/核心守则.md"
[ -f "项目工作流/本地交接/TASK_CARD.md" ] && [ "$(cat "项目工作流/本地交接/TASK_CARD.md")" = "card-keep" ] \
    || fail "G10: non-Git rollback.sh deleted or altered 项目工作流/本地交接/TASK_CARD.md"
pass "G10: non-Git rollback.sh preserves 项目工作流/ and 项目工作流/本地交接/"

# --- G11: fix_attempt.sh catches --falsified oscillation (not X -> not Y -> not X) -> Exit 203 ---
G11_DIR="${TMP_ROOT}/g11-falsified-osc"
init_git_repo "$G11_DIR"
mkdir -p src .agents
printf 'v0\n' > src/a.txt
git add src/a.txt
git commit -q -m "g11 initial"

printf 'v1\n' > src/a.txt
expect_status 0 "G11: fix_attempt.sh attempt 1 with --falsified 'not X'" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-FOSC --hypothesis "H1" --falsified "not X" --error-sig "STUCK_SIG"
printf 'v2\n' > src/a.txt
expect_status 0 "G11: fix_attempt.sh attempt 2 with --falsified 'not Y'" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-FOSC --hypothesis "H2" --falsified "not Y" --error-sig "STUCK_SIG"
printf 'v3\n' > src/a.txt
expect_status 203 "G11: fix_attempt.sh blocks --falsified oscillation back to 'not X' with same error-sig (Exit 203)" \
    bash "$WORKFLOW_PACK/scripts/fix_attempt.sh" BUG-FOSC --hypothesis "H3" --falsified "not X" --error-sig "STUCK_SIG"

printf 'ALL PASS: %s v2 workflow assertions\n' "$PASS_COUNT"
