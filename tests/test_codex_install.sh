#!/usr/bin/env bash
# Installer regression tests use only temporary Git and non-Git directories.
set -euo pipefail
SOURCE_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
STARTER_PACK="$SOURCE_DIR/开设项目时直接拖动"
TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/codex-install-test.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT
export LC_ALL=C
INSTALL='./项目工作流/scripts/install_codex_workflow.sh'
ENTRY='<!-- BEGIN CODEX PROJECT WORKFLOW -->'
END_MARKER='<!-- END CODEX PROJECT WORKFLOW -->'
ROUTE='项目工作流/核心守则.md'
LEGACY_ROUTE='项目工作流/遇到什么任务就看什么.md'
V2_ENTRY='接到或继续本项目任务时，先实际打开项目根目录下的 `项目工作流/核心守则.md`，按它的风险×工作量分级与 1-Hop 路由选择手册、机械门禁与任务交接。以当前项目的真实代码与 L1 契约为准。'
LEGACY_ENTRY='接到或继续本项目任务时，先实际打开项目根目录下的 `项目工作流/遇到什么任务就看什么.md`，按它选择文档、检查与任务交接。以当前项目的规则和事实为准。'
CASE_COUNT=0

pass() {
    CASE_COUNT=$((CASE_COUNT + 1))
    printf 'PASS: %s\n' "$*"
}

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

project() {
    local name="$1"
    mkdir "$TMP_DIR/$name"
    cd "$TMP_DIR/$name"
    cp -R "$STARTER_PACK" '项目工作流'
}

install() {
    bash "$INSTALL" >"$TMP_DIR/install.log" 2>&1 || {
        cat "$TMP_DIR/install.log" >&2
        fail 'installation failed'
    }
}

expect_failure() {
    local expected="$1" output
    shift
    if "$@" >"$TMP_DIR/install.log" 2>&1; then fail 'unexpected installation success'; fi
    output=$(cat "$TMP_DIR/install.log")
    [[ "$output" == *"$expected"* ]] || { cat "$TMP_DIR/install.log" >&2; fail "missing $expected"; }
}

assert_entry() {
    local rule="$1"
    [ "$(grep -cF "$ENTRY" "$rule")" -eq 1 ] || fail "wrong number of start markers in $rule"
    [ "$(grep -cF "$END_MARKER" "$rule")" -eq 1 ] || fail "wrong number of end markers in $rule"
    grep -qF "$ROUTE" "$rule" || fail "entry does not point to $ROUTE in $rule"
    if grep -qF "$LEGACY_ROUTE" "$rule"; then
        fail "legacy v1 entry still present in $rule"
    fi
    [ -f "$ROUTE" ] || fail "missing 0-Hop kernel $ROUTE"
    [ ! -e '.codex-workflow-install.lock' ] || fail 'installation lock was left behind'
}

render_expected_contract() {
    local tpl="$1" project_name="$2" head_sha="$3" today="$4" out="$5"
    T_PROJECT="$project_name" T_SHA="$head_sha" T_TODAY="$today" awk '
    function rep(s, k, v,   out_s, i) {
        out_s = ""
        while ((i = index(s, k)) > 0) {
            out_s = out_s substr(s, 1, i - 1) v
            s = substr(s, i + length(k))
        }
        return out_s s
    }
    {
        line = $0
        line = rep(line, "{{PROJECT_NAME}}", ENVIRON["T_PROJECT"])
        line = rep(line, "{{HEAD_SHA}}", ENVIRON["T_SHA"])
        line = rep(line, "{{TODAY}}", ENVIRON["T_TODAY"])
        line = rep(line, "{{INIT_DATE}}", ENVIRON["T_TODAY"])
        print line
    }' "$tpl" >"$out"
}

# Case 1: plain folder with spaces initializes 0-Hop entry and rendered DRAFT contract without touching sibling
project '新项目 with spaces'
plain_project=$PWD
mkdir "$TMP_DIR/sibling"
install
assert_entry AGENTS.md
[ ! -e .git ] && [ ! -e .agents/TASK_CARD.md ] || fail 'unexpected Git or task card setup'
render_expected_contract '项目工作流/项目契约模板.md' '新项目 with spaces' 'UNVERIFIED' "$(date +%Y-%m-%d)" "$TMP_DIR/expected.contract"
cmp "$TMP_DIR/expected.contract" .agents/PROJECT_CONTRACT.md || fail 'contract does not match rendered v2 starter draft'
[ -f .agents/workflow.config ] || fail 'configuration skeleton missing'
[ -f .agents/.gitignore ] || fail 'ignore policy missing'
[ -z "$(ls -A "$TMP_DIR/sibling")" ] || fail 'adjacent folder was changed'
pass 'plain folder with spaces installs 0-Hop entry and initializes draft without touching sibling'

# Case 2: idempotency on repeated installation
cp AGENTS.md "$TMP_DIR/agents.once"
install
assert_entry AGENTS.md
cmp "$TMP_DIR/agents.once" AGENTS.md || fail 'an unchanged install rewrote the rules'
pass 'repeated installation leaves one identical 0-Hop entry'

# Case 3: existing Git project preserves CRLF bytes, contract, config, decisions, and active task card
project 'existing Git project'
git init -q
printf '# Current rules\r\n\r\nKeep every original byte.' > AGENTS.md
cp AGENTS.md "$TMP_DIR/agents.before"
mkdir -p .agents/decisions
printf 'contract_status: CONFIRMED\n' > .agents/PROJECT_CONTRACT.md
printf 'TEST_CMD="bash tests/existing.sh"\n' > .agents/workflow.config
printf 'task_id: KEEP\nstatus: ACTIVE\n' > .agents/TASK_CARD.md
printf 'TASK_CARD.md\n' > .agents/.gitignore
printf 'existing decision\n' > .agents/decisions/ADR-001.md
cp -R .agents "$TMP_DIR/state.before"
install
assert_entry AGENTS.md
before_bytes=$(wc -c < "$TMP_DIR/agents.before" | tr -d ' ')
head -c "$before_bytes" AGENTS.md | cmp "$TMP_DIR/agents.before" - || fail 'existing rule bytes changed'
for path in PROJECT_CONTRACT.md workflow.config TASK_CARD.md .gitignore decisions/ADR-001.md; do
    cmp "$TMP_DIR/state.before/$path" ".agents/$path" || fail "existing $path changed"
done
pass 'existing Git project preserves CRLF rules, contract, configuration, decisions, and active task card'

# Case 4: AGENTS.override.md precedence moves entry cleanly without altering user bytes
printf 'Time-specific project override.\n' > AGENTS.override.md
cp AGENTS.override.md "$TMP_DIR/override.before"
install
assert_entry AGENTS.override.md
cmp "$TMP_DIR/agents.before" AGENTS.md || fail 'old entry was not removed cleanly from base rules'
before_bytes=$(wc -c < "$TMP_DIR/override.before" | tr -d ' ')
head -c "$before_bytes" AGENTS.override.md | cmp "$TMP_DIR/override.before" - || fail 'existing override bytes changed'
cp AGENTS.override.md "$TMP_DIR/override.once"
install
cmp "$TMP_DIR/override.once" AGENTS.override.md || fail 'override is not idempotent'
pass 'AGENTS.override.md moves the previous installation without touching either user-authored rule body'

# Case 5: empty AGENTS.override.md receives entry instead of shadowing it
project 'empty override'
printf 'keep the base file as it is\n' > AGENTS.md
cp AGENTS.md "$TMP_DIR/empty-case-base"
: > AGENTS.override.md
install
assert_entry AGENTS.override.md
cmp "$TMP_DIR/empty-case-base" AGENTS.md || fail 'installer modified inactive base rules'
pass 'an empty override receives the 0-Hop entry instead of shadowing it'

# Case 6: malformed or tampered marker aborts before modifying project state
project 'malformed marker'
printf '%s\n%s\n' 'original rules' "$ENTRY" > AGENTS.md
cp AGENTS.md "$TMP_DIR/malformed-before"
expect_failure '接入标记不完整' bash "$INSTALL"
cmp "$TMP_DIR/malformed-before" AGENTS.md || fail 'malformed rules changed'
[ ! -e .agents ] && [ ! -e .codex-workflow-install.lock ] || fail 'preflight left files behind'
printf '%s\n## 本项目工作流\n\n手工篡改内容\n%s\n' "$ENTRY" "$END_MARKER" > AGENTS.md
cp AGENTS.md "$TMP_DIR/tampered-before"
expect_failure '内容已被编辑' bash "$INSTALL"
cmp "$TMP_DIR/tampered-before" AGENTS.md || fail 'tampered rules changed'
[ ! -e .agents ] && [ ! -e .codex-workflow-install.lock ] || fail 'tampered preflight left files behind'
pass 'malformed or tampered markers abort before modifying project state'

# Case 7: symlink in project state rejected without touching target
project 'linked project state'
ln -s "$TMP_DIR/sibling" .agents
expect_failure '是符号链接' bash "$INSTALL"
[ -z "$(ls -A "$TMP_DIR/sibling")" ] && [ ! -e AGENTS.md ] || fail 'linked external state was modified'
pass 'a symlink in the project state cannot redirect the installation into a sibling'

# Case 8: calling installer from wrong working directory rejected
cd "$TMP_DIR/sibling"
expect_failure '项目根目录' bash "$plain_project/项目工作流/scripts/install_codex_workflow.sh"
[ -z "$(ls -A .)" ] || fail 'installer wrote to a different root'
pass 'calling the installer from a different root leaves that folder empty'

# Case 9: starter pack excludes source maintenance tools and legacy v1 artifacts
[ ! -e "$STARTER_PACK/tests" ] && [ ! -e "$STARTER_PACK/scripts/sync_pack.sh" ] \
    && [ ! -e "$STARTER_PACK/references" ] && [ ! -e "$STARTER_PACK/遇到什么任务就看什么.md" ] \
    || fail 'source checks or legacy v1 files were copied into the project pack'
pass 'the project pack ships v2 runtime files and keeps source maintenance tools out'

# Case 10: smooth v1 -> v2 in-place upgrade on both LF and CRLF AGENTS.md without altering surrounding bytes
project 'v1 to v2 upgrade LF'
printf '# Project LF\n\nKeep prefix bytes untouched.\n\n%s\n## 本项目工作流\n\n%s\n%s\n\n# Footer LF\nKeep suffix bytes.' \
    "$ENTRY" "$LEGACY_ENTRY" "$END_MARKER" > AGENTS.md
printf '# Project LF\n\nKeep prefix bytes untouched.\n\n%s\n## 本项目工作流\n\n%s\n%s\n\n# Footer LF\nKeep suffix bytes.' \
    "$ENTRY" "$V2_ENTRY" "$END_MARKER" > "$TMP_DIR/expected-v2-lf"
install
assert_entry AGENTS.md
cmp "$TMP_DIR/expected-v2-lf" AGENTS.md || fail 'LF v1->v2 upgrade altered surrounding bytes or block format'
install
cmp "$TMP_DIR/expected-v2-lf" AGENTS.md || fail 'LF v1->v2 upgrade is not idempotent'

project 'v1 to v2 upgrade CRLF'
printf '# Project CRLF\r\n\r\nKeep CRLF prefix bytes.\r\n\r\n%s\r\n## 本项目工作流\r\n\r\n%s\r\n%s\r\n\r\n# Footer CRLF\r\nKeep CRLF suffix.' \
    "$ENTRY" "$LEGACY_ENTRY" "$END_MARKER" > AGENTS.md
printf '# Project CRLF\r\n\r\nKeep CRLF prefix bytes.\r\n\r\n%s\r\n## 本项目工作流\r\n\r\n%s\r\n%s\r\n\r\n# Footer CRLF\r\nKeep CRLF suffix.' \
    "$ENTRY" "$V2_ENTRY" "$END_MARKER" > "$TMP_DIR/expected-v2-crlf"
install
assert_entry AGENTS.md
cmp "$TMP_DIR/expected-v2-crlf" AGENTS.md || fail 'CRLF v1->v2 upgrade altered surrounding bytes or CRLF line endings'
install
cmp "$TMP_DIR/expected-v2-crlf" AGENTS.md || fail 'CRLF v1->v2 upgrade is not idempotent'
pass 'smooth v1->v2 in-place upgrade on LF and CRLF AGENTS.md preserves surrounding bytes'

# Case 11: v1 -> v2 migration when AGENTS.override.md exists
project 'v1 to v2 migration with override'
printf '# Base project rules\r\n\r\nPreserve base body exactly.' > "$TMP_DIR/v1-base-body"
printf '# Base project rules\r\n\r\nPreserve base body exactly.\r\n\r\n%s\r\n## 本项目工作流\r\n\r\n%s\r\n%s\r\n' \
    "$ENTRY" "$LEGACY_ENTRY" "$END_MARKER" > AGENTS.md
printf '# Override rules\n\nKeep override prefix.' > AGENTS.override.md
cp AGENTS.override.md "$TMP_DIR/v1-override-body"
printf '# Override rules\n\nKeep override prefix.\n\n%s\n## 本项目工作流\n\n%s\n%s\n' \
    "$ENTRY" "$V2_ENTRY" "$END_MARKER" > "$TMP_DIR/expected-v2-override"
install
assert_entry AGENTS.override.md
cmp "$TMP_DIR/v1-base-body" AGENTS.md || fail 'legacy v1 block was not cleanly stripped from inactive AGENTS.md'
cmp "$TMP_DIR/expected-v2-override" AGENTS.override.md || fail 'v2 block was not cleanly installed into active AGENTS.override.md'
install
cmp "$TMP_DIR/v1-base-body" AGENTS.md || fail 'override migration base file changed on re-run'
cmp "$TMP_DIR/expected-v2-override" AGENTS.override.md || fail 'override migration override file changed on re-run'
pass 'v1->v2 migration strips legacy block from inactive AGENTS.md and installs v2 block into active AGENTS.override.md'

printf 'ALL PASS: %s Codex installation checks\n' "$CASE_COUNT"
