#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# shellcheck source=../src/config_parser.sh
source "$ROOT/src/config_parser.sh"
# shellcheck source=reposync.config
load_config "$SCRIPT_DIR/reposync.config"
# shellcheck source=../src/reposync.sh
source "$ROOT/src/reposync.sh"

OUTPUT_ROOT="${OUTPUT_ROOT:-./output}"

if [[ -z "${1:-}" || -z "${2:-}" ]]; then
    echo "ERROR: Missing task ID or DryRun log path."
    echo
    echo "Usage:"
    echo "  ./operation/realrun.sh <task-id> /path/to/DryRunFull_*.csv"
    echo
    echo "Available DryRun logs:"
    find "$OUTPUT_ROOT" -type f -name "DryRun*.csv"
    exit 1
fi

task_id="$1"
log_csv="$2"
task_index="$(task_index_for_id "$task_id")" || { echo "ERROR: Unknown task ID: $task_id" >&2; exit 1; }
run_realrun_from_log "$log_csv" "${TASK_TARGET[$task_index]}" "${OUTPUT_ROOT}/${task_id}" "$task_id"
