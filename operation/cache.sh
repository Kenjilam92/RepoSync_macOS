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

cache_run_dir="$(create_cache_run_dir)"
CACHE_ROOT="$cache_run_dir"

echo "Caching all sources and targets into: $CACHE_ROOT"
cache_all_task_directories
echo "Cache run complete: $CACHE_ROOT"
