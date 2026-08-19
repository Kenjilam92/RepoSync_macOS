#!/usr/bin/env bash

# Ensure we are running under Bash, not sh
[ -z "$BASH_VERSION" ] && echo "ERROR: Must run with bash" && exit 1

SCRIPT_DIR="$(dirname "$0")"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# shellcheck source=../src/config_parser.sh
source "$ROOT/src/config_parser.sh"
# shellcheck source=reposync.config
load_config "$SCRIPT_DIR/reposync.config"

if [[ ${#TASK_TARGET[@]} -eq 0 ]]; then
    echo "ERROR: No tasks are configured." >&2
    exit 1
fi

for TARGET_DIR in "${TASK_TARGET[@]}"; do
    echo "Cleaning empty folders inside:"
    echo "$TARGET_DIR"
    echo

    # Find and delete empty directories (deepest first)
    find "$TARGET_DIR" -type d -empty -print -delete
done

echo
echo "Cleanup complete."
