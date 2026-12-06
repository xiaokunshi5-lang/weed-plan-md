#!/usr/bin/env bash
# 初始化与校验消费项目长任务状态锚点 .agents/TASK_CARD.md。
set -euo pipefail

SUBCMD="${1:-}"
usage() {
    echo "用法:" >&2
    echo "  bash scripts/task_card.sh init <task-id> <plan|fix|ui> <S|M|L> [base-tag] [--force]" >&2
    echo "  bash scripts/task_card.sh --validate [path]" >&2
    exit 1
}

[ -n "$SUBCMD" ] || usage
shift

case "$SUBCMD" in
    init)
        force=0; pos=()
        for arg in "$@"; do
            case "$arg" in --force) force=1 ;; -*) usage ;; *) pos+=("$arg") ;; esac
        done
        { [ "${#pos[@]}" -ge 3 ] && [ "${#pos[@]}" -le 4 ]; } || usage
        task_id="${pos[0]}"; workflow="${pos[1]}"; tier="${pos[2]}"; base_tag="${pos[3]:-}"
        [ -n "$task_id" ] || usage
        case "$workflow" in plan|fix|ui) ;; *) echo "ERROR: workflow must be plan|fix|ui (got: $workflow)" >&2; exit 1 ;; esac
        case "$tier" in S|M|L) ;; *) echo "ERROR: tier must be S|M|L (got: $tier)" >&2; exit 1 ;; esac
        pack_dir="${WORKFLOW_PACK_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
        tpl_path="${pack_dir}/任务交接卡模板.md"
        [ -f "$tpl_path" ] || { echo "ERROR: missing template: $tpl_path" >&2; exit 1; }
        card_path="${TASK_CARD_PATH:-.agents/TASK_CARD.md}"
        if [ -e "$card_path" ] && [ "$force" -ne 1 ]; then
            echo "ERROR: TASK_CARD already exists: $card_path (pass --force to overwrite)" >&2
            exit 1
        fi
        if [ -z "$base_tag" ]; then
            base_tag="$(git rev-parse --short HEAD 2>/dev/null || true)"
            [ -n "$base_tag" ] || base_tag="UNSET"
        fi
        mkdir -p "$(dirname "$card_path")"
        T_ID="$task_id" T_WF="$workflow" T_TR="$tier" T_BT="$base_tag" awk '
        function rep(s, k, v,   out, i) {
            out = ""
            while ((i = index(s, k)) > 0) {
                out = out substr(s, 1, i - 1) v
                s = substr(s, i + length(k))
            }
            return out s
        }
        {
            line = $0
            line = rep(line, "{{TASK_ID}}", ENVIRON["T_ID"])
            line = rep(line, "{{plan|fix|ui}}", ENVIRON["T_WF"])
            line = rep(line, "{{S|M|L}}", ENVIRON["T_TR"])
            line = rep(line, "{{ACTIVE|BLOCKED|READY_FOR_GATE|DONE}}", "ACTIVE")
            line = rep(line, "{{BASE_TAG_OR_COMMIT}}", ENVIRON["T_BT"])
            print line
        }' "$tpl_path" >"$card_path"
        echo "PASS: initialized $card_path ($task_id / $workflow / $tier / $base_tag)"
        ;;
    --validate)
        [ "$#" -le 1 ] || usage
        card_path="${1:-${TASK_CARD_PATH:-.agents/TASK_CARD.md}}"
        [ -s "$card_path" ] || { echo "ERROR: missing or empty TASK_CARD: $card_path" >&2; exit 1; }
        line_count=$(wc -l <"$card_path" | tr -d ' ')
        [ "$line_count" -le 60 ] || { echo "ERROR: TASK_CARD exceeds 60 lines ($line_count): $card_path" >&2; exit 1; }
        for key in task_id workflow tier status attempt_count base_tag; do
            awk -v k="$key" '$0 ~ ("^" k ":[[:space:]]*") {
                v = $0; sub("^" k ":[[:space:]]*", "", v); sub(/[[:space:]]+$/, "", v)
                if (v ~ /^".*"$/ || v ~ /^\x27.*\x27$/) { v = substr(v, 2, length(v) - 2); gsub(/^[[:space:]]+|[[:space:]]+$/, "", v) }
                if (length(v) > 0 && v !~ /^#/) { ok = 1; exit 0 }
            } END { exit (ok ? 0 : 1) }' "$card_path" || { echo "ERROR: missing or empty YAML key '$key:' in $card_path" >&2; exit 1; }
        done
        for n in 1 2 3 4; do
            grep -Eq "^## ${n}\." "$card_path" || { echo "ERROR: missing heading '## ${n}.' in $card_path" >&2; exit 1; }
        done
        if grep -q '{{' "$card_path"; then
            echo "ERROR: unresolved {{...}} placeholder in $card_path" >&2
            exit 1
        fi
        echo "PASS: valid TASK_CARD"
        ;;
    *)
        usage
        ;;
esac
