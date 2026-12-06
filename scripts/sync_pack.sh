#!/usr/bin/env bash
# 同步或校验根目录权威文件与「开设项目时直接拖动/」分发包零漂移（显式 21 文件白名单）。
set -euo pipefail

MODE="${1:-}"
if [ "$#" -ne 1 ] || { [ "$MODE" != "--sync" ] && [ "$MODE" != "--check" ]; }; then
    echo "用法: bash scripts/sync_pack.sh <--sync|--check>" >&2
    exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACK_DIR="${ROOT_DIR}/开设项目时直接拖动"

WHITELIST=(
    "核心守则.md"
    "任务交接卡模板.md"
    "计划工作流.md"
    "程序修复工作流.md"
    "UI审美与开源组件借鉴工作流.md"
    "项目契约模板.md"
    "项目适配与契约初始化工作流.md"
    "工作流完善调研与实施计划.md"
    "references/oss_dependency_guard.md"
    "references/watchdog_and_recovery.md"
    "references/ui_css_arsenal.md"
    "scripts/capture_baseline.sh"
    "scripts/fix_attempt.sh"
    "scripts/init_project_contract.sh"
    "scripts/rollback.sh"
    "scripts/sync_pack.sh"
    "scripts/task_card.sh"
    "scripts/ui_tactile_kit.js"
    "scripts/watchdog_gate.sh"
    "tests/check_markdown_links.sh"
    "tests/test_project_aware_workflow.sh"
)

in_whitelist() {
    local needle="$1" item
    for item in "${WHITELIST[@]}"; do
        [ "$item" = "$needle" ] && return 0
    done
    return 1
}

if [ "$MODE" = "--sync" ]; then
    for rel in "${WHITELIST[@]}"; do
        src="${ROOT_DIR}/${rel}"
        dst="${PACK_DIR}/${rel}"
        [ -f "$src" ] || { echo "ERROR: missing source file: $rel" >&2; exit 1; }
        mkdir -p "$(dirname "$dst")"
        rm -f "$dst" && cp -p "$src" "$dst"
    done
    echo "PASS: synced ${#WHITELIST[@]} files to 开设项目时直接拖动/"
    exit 0
fi

[ -d "$PACK_DIR" ] || { echo "ERROR: pack directory missing: $PACK_DIR" >&2; exit 1; }
for rel in "${WHITELIST[@]}"; do
    src="${ROOT_DIR}/${rel}"
    dst="${PACK_DIR}/${rel}"
    if [ ! -f "$src" ] || [ ! -f "$dst" ] || ! cmp -s "$src" "$dst"; then
        echo "ERROR: out of sync: $rel" >&2
        exit 1
    fi
done
while IFS= read -r -d '' found_file; do
    rel="${found_file#"${PACK_DIR}/"}"
    [ "$(basename "$rel")" = ".DS_Store" ] && continue
    [ "$rel" = "README.md" ] && continue
    in_whitelist "$rel" || { echo "ERROR: unexpected extra file in pack: $rel" >&2; exit 1; }
done < <(find "$PACK_DIR" -type f -print0)
echo "PASS: workflow pack is in sync (${#WHITELIST[@]} files)"
