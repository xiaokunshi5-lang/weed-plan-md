#!/usr/bin/env bash
# 同步或校验根目录权威文件与「开设项目时直接拖动/」分发包零漂移（仅包含项目使用的文件）。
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
    "工程交付手册.md"
    "高标攻坚手册.md"
    "项目契约手册.md"
    "UI工程与审美手册.md"
    "项目契约模板.md"
    "任务交接卡模板.md"
    "本地交接/.gitignore"
    "scripts/capture_baseline.sh"
    "scripts/contract_check.sh"
    "scripts/diff_risk_check.sh"
    "scripts/fix_attempt.sh"
    "scripts/init_project_contract.sh"
    "scripts/install_codex_workflow.sh"
    "scripts/rollback.sh"
    "scripts/task_card.sh"
    "scripts/ui_tactile_kit.js"
    "scripts/watchdog_gate.sh"
)

in_whitelist() {
    local needle="$1" item
    for item in "${WHITELIST[@]}"; do
        [ "$item" = "$needle" ] && return 0
    done
    return 1
}

if [ "$MODE" = "--sync" ]; then
    # 移除旧版 v1 残留文档与源仓维护工具，其余意外文件由 --check 报出。
    rm -f "$PACK_DIR/计划工作流.md" \
        "$PACK_DIR/程序修复工作流.md" \
        "$PACK_DIR/UI审美与开源组件借鉴工作流.md" \
        "$PACK_DIR/项目适配与契约初始化工作流.md" \
        "$PACK_DIR/遇到什么任务就看什么.md" \
        "$PACK_DIR/references/oss_dependency_guard.md" \
        "$PACK_DIR/references/watchdog_and_recovery.md" \
        "$PACK_DIR/references/ui_css_arsenal.md" \
        "$PACK_DIR/scripts/sync_pack.sh" \
        "$PACK_DIR/tests/check_markdown_links.sh" \
        "$PACK_DIR/tests/test_project_aware_workflow.sh"
    if [ -d "$PACK_DIR/references" ]; then rmdir "$PACK_DIR/references" 2>/dev/null || :; fi
    if [ -d "$PACK_DIR/tests" ]; then rmdir "$PACK_DIR/tests" 2>/dev/null || :; fi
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
