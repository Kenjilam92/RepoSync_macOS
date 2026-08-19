#!/bin/bash
SCRIPT_DIR="$(dirname "$0")"
MAIN="$SCRIPT_DIR/../src/reposync.sh"
if [[ -z "$1" ]]; then
        echo "ERROR: Missing DryRun log path."
        echo ""
        echo "Usage:"
        echo "  ./reposync.sh false /path/to/DryRun_*.csv"
        echo ""
        echo "Available DryRun logs:"
        find "$OUTPUT_ROOT" -type f -name "DryRun*.csv"
        echo ""
        exit 1
    fi
bash "$MAIN" false "$1"
