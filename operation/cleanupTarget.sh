#!/bin/bash

# Ensure we are running under Bash, not sh
[ -z "$BASH_VERSION" ] && echo "ERROR: Must run with bash" && exit 1

SCRIPT_DIR="$(dirname "$0")"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

CONFIG="$ROOT/src/reposync.config"
source "$CONFIG"

TARGET_DIR="$TARGET"

echo "Cleaning empty folders inside:"
echo "$TARGET_DIR"
echo ""

# Find and delete empty directories (deepest first)
find "$TARGET_DIR" -type d -empty -print -delete

echo ""
echo "Cleanup complete."