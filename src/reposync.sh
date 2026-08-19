#!/bin/bash
[ -z "$BASH_VERSION" ] && echo "ERROR: Must run with bash" && exit 1

CONFIG_FILE="$(dirname "$0")/reposync.config"
source "$CONFIG_FILE"

CACHE_DIR="$OUTPUT_ROOT/cache"
mkdir -p "$CACHE_DIR"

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

# -------------------------------
# SOURCE INDEX (name + size) via file
# -------------------------------
build_source_index() {
    local root="$1"
    local outfile="$2"

    echo "Building SOURCE index..."
    > "$outfile"

    while IFS= read -r file; do
        base="${file##*/}"
        size=$(stat -f%z "$file")
        key="${base}"
        echo "$key|$file" >> "$outfile"
    done < <(find "$root" -type f)
}

get_source_index() {
    local root="$1"
    local cachefile="$2"

    if [[ -f "$cachefile" ]]; then
        echo "Using cached SOURCE index: $cachefile"
    else
        build_source_index "$root" "$cachefile"
    fi
}

# lookup: given key, return source file path (or empty)
lookup_source_file() {
    local key="$1"
    local cachefile="$2"
    grep -F -m1 "$key|" "$cachefile" | cut -d'|' -f2-
}

# -------------------------------
# FULL DRYRUN (duplicate + conflict + orphan)
# -------------------------------
run_dryrun_full() {
    local outdir
    outdir=$(make_output_dir)

    local logdir="$outdir/dryrunfull_logs"
    mkdir -p "$logdir"

    local csv="$logdir/DryRunFull_$(timestamp).csv"
    echo "Action,TargetPath,SourcePath,LibPath,HashOrSize" > "$csv"

    echo "Running FULL DRYRUN"
    echo "Source: $SOURCE"
    echo "Target: $TARGET"
    echo "Output: $csv"

    local cachefile="$CACHE_DIR/source_index.txt"
    get_source_index "$SOURCE" "$cachefile"
    echo "Source index ready: $cachefile"
    
    while IFS= read -r target_file; do
        relpath="${target_file#$TARGET/}"
        base="${relpath##*/}"
        ext="${relpath##*.}"
        name="${base%.*}"
        size=$(stat -f%z "$target_file")
        key="${base}"
        source_file="$(lookup_source_file "$key" "$cachefile")"

        if [[ -n "$source_file" ]]; then
            sha_target=$(shasum -a 256 "$target_file" | awk '{print $1}')
            sha_source=$(shasum -a 256 "$source_file" | awk '{print $1}')

            if [[ "$sha_target" == "$sha_source" ]]; then
                echo "looking $key in source index"
                echo "Identical,$relpath,$source_file,,${sha_target}" >> "$csv"
            else
                echo "Conflict,$relpath,$source_file,lib/$ext/$base,${sha_target}" >> "$csv"
            fi
        else
            echo "Orphan,$relpath,,lib/$ext/$base,${size}" >> "$csv"
        fi

    done < <(find "$TARGET" -type f)

    echo "DryRunFull complete."
}

# -------------------------------
# REALRUN FROM LOG
# -------------------------------
run_realrun_from_log() {
    local log_csv="$1"

    if [[ ! -f "$log_csv" ]]; then
        echo "ERROR: DryRun log not found: $log_csv"
        exit 1
    fi

    local outdir
    outdir=$(make_output_dir)

    local libdir="$outdir/lib"
    mkdir -p "$libdir"

    local logdir="$outdir/logs"
    mkdir -p "$logdir"

    local csv="$logdir/ExecutionLog_FromLog_$(timestamp).csv"
    echo "Action,OriginalPath,NewPath,HashOrSize" > "$csv"

    echo "Running REALRUN (from log)"
    echo "Log: $log_csv"

    tail -n +2 "$log_csv" | while IFS=',' read -r action targetpath sourcepath libpath hash; do

        if [[ "$action" == "Orphan" ]]; then
            continue
        fi

        target_file="$TARGET/$targetpath"
        if [[ ! -f "$target_file" ]]; then
            continue
        fi
        

        base="${targetpath##*/}"
        ext="${targetpath##*.}"
        name="${base%.*}"
        size=$(stat -f%z "$target_file")
        
        if [[ "$action" == "Identical" ]]; then
            rm "$target_file"
            echo "Identical,$targetpath,Delete,$size" >> "$csv"
            continue
        fi

        # if [[ "$action" == "Conflict" ]]; then
            # extdir="$libdir/$ext"
            # mkdir -p "$extdir"

            # counter=1
            # candidate="$extdir/${name}_$counter.$ext"

            # while [[ -f "$candidate" ]]; do
            #     counter=$((counter + 1))
            #     candidate="$extdir/${name}_$counter.$ext"
            # done

            # mv "$target_file" "$candidate"
            # echo "Moved,$targetpath,$candidate,$size" >> "$csv"
        # fi

    done

    echo "RealRunFromLog complete."
}

# -------------------------------
# ENTRY POINT
# -------------------------------
case "$1" in
    true) run_dryrun_full ;;
    false) run_realrun_from_log "$2" ;;
esac
