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

if [[ -n "${1:-}" ]]; then
    CACHE_ROOT="$1"
    echo "Using cache run: $CACHE_ROOT"
    validate_cache_run
else
    cache_run_dir="$(create_cache_run_dir)"
    CACHE_ROOT="$cache_run_dir"
    echo "No cache run supplied; caching all sources and targets into: $CACHE_ROOT"
    cache_all_task_directories
fi

echo "Comparing cached snapshots and exporting action plans..."
for i in "${!TASK_IDS[@]}"; do
    id="${TASK_IDS[$i]}"
    source_dir="${TASK_SOURCE[$i]}"
    target_dir="${TASK_TARGET[$i]}"

    duplicate_of=""
    for previous in "${!TASK_IDS[@]}"; do
        [[ "$previous" -ge "$i" ]] && break
        if [[ "${TASK_SOURCE[$previous]}" == "$source_dir" && "${TASK_TARGET[$previous]}" == "$target_dir" ]]; then
            duplicate_of="${TASK_IDS[$previous]}"
            break
        fi
    done
    if [[ -n "$duplicate_of" ]]; then
        echo "Skipping task '$id': same source and target as '$duplicate_of'."
        continue
    fi

    source_cache_dir="$(cache_dir_for_path "$source_dir")"
    target_cache_dir="$(cache_dir_for_path "$target_dir")"
    run_dryrun_full "$source_dir" "$target_dir" "$source_cache_dir" "$target_cache_dir" "$id" "${TASK_ACTIONS[$i]}"
done
