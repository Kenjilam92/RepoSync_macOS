#!/bin/bash

CONFIG_FILE="$(dirname "$0")/reposync.config"
source "$CONFIG_FILE"

timestamp() {
    date +"%Y-%m-%d_%H-%M-%S"
}

make_output_dir() {
    local dir="$OUTPUT_ROOT"
    mkdir -p "$dir"
    echo "$dir"
}

parse_rsync_output_to_csv() {
    local input="$1"
    local csv="$2"

    echo "ChangeType,Path" > "$csv"

    echo "$input" | while IFS= read -r line; do
        if [[ "$line" =~ ^[\*\<\>ch\.]{2} ]]; then
            ct="${line:0:2}"
            path="$(echo "${line:2}" | sed 's/^ *//')"
            echo "$ct,$path" >> "$csv"
        fi
    done
}

run_rsync() {
    local dryrun="$1"

    local outdir
    outdir=$(make_output_dir)

    local csv="$outdir/$( [ "$dryrun" = true ] && echo "DryRun_$(timestamp).csv" || echo "ExecutionLog_$(timestamp).csv" )"

    echo "Running RepoSync (dryrun=$dryrun)"
    echo "Source: $SOURCE"
    echo "Target: $TARGET"
    echo "Output: $outdir"

    if [ "$dryrun" = true ]; then
        rsync_output=$(rsync -avh --delete --dry-run --itemize-changes "$SOURCE/" "$TARGET/" 2>&1)
    else
        rsync_output=$(rsync -avh --delete --itemize-changes "$SOURCE/" "$TARGET/" 2>&1)
    fi

    if [ "$ENABLE_CSV_LOG" = true ]; then
        parse_rsync_output_to_csv "$rsync_output" "$csv"
        echo "CSV log written to: $csv"
    fi

    echo "RepoSync complete."
}

# Allow direct execution:
if [[ "$1" == "true" ]]; then
    run_rsync true
elif [[ "$1" == "false" ]]; then
    run_rsync false
fi
