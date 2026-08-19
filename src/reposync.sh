#!/bin/bash
[ -z "$BASH_VERSION" ] && echo "ERROR: Must run with bash" && exit 1

timestamp() {
    date +"%Y-%m-%d_%H-%M-%S"
}

make_output_dir() {
    local dir="$1"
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
# DIRECTORY SNAPSHOT (name + path + SHA-256 + size) via file
# -------------------------------
build_directory_index() {
    local root="$1"
    local outfile="$2"

    if [[ ! -d "$root" ]]; then
        echo "ERROR: Cannot cache unavailable directory: $root" >&2
        return 1
    fi

    local tmpfile="${outfile}.tmp.$$"
    echo "Caching directory snapshot: $root"
    > "$tmpfile"

    while IFS= read -r file; do
        base="${file##*/}"
        size=$(stat -f%z "$file") || { rm -f "$tmpfile"; return 1; }
        hash=$(shasum -a 256 "$file" | awk '{print $1}') || { rm -f "$tmpfile"; return 1; }
        echo "$base|$file|$hash|$size" >> "$tmpfile"
    done < <(find "$root" -type f)

    mv "$tmpfile" "$outfile"
}

get_directory_index() {
    local root="$1"
    local cachefile="$2"

    if [[ -f "$cachefile" ]]; then
        echo "Using cached file index: $cachefile"
    else
        build_directory_index "$root" "$cachefile"
    fi
}

# Lookup: given key, return the complete cached file record (or empty).
lookup_source_file() {
    local key="$1"
    local cachefile="$2"
    grep -F -m1 "$key|" "$cachefile"
}

action_for_status() {
    local actions="$1"
    local status="$2"
    local entry key value
    IFS=',' read -r -a entries <<< "$actions"
    for entry in "${entries[@]}"; do
        key="${entry%%:*}"
        value="${entry#*:}"
        if [[ "$key" == "$status" ]]; then
            printf '%s\n' "$value"
            return
        fi
    done
    printf 'skip\n'
}

prepare_task_caches() {
    local source_dir="$1"
    local target_dir="$2"
    local source_cache_dir="$3"
    local target_cache_dir="$4"

    mkdir -p "$source_cache_dir" "$target_cache_dir"
    get_directory_index "$source_dir" "${source_cache_dir%/}/file_index.txt"
    get_directory_index "$target_dir" "${target_cache_dir%/}/file_index.txt"
}

create_cache_run_dir() {
    local cache_base="${CACHE_ROOT%/}"
    local cache_run="$cache_base/$(timestamp)"
    local counter=1

    mkdir -p "$cache_base"
    while ! mkdir "$cache_run" 2>/dev/null; do
        cache_run="$cache_base/$(timestamp)_$counter"
        counter=$((counter + 1))
    done
    printf '%s\n' "$cache_run"
}

cache_all_task_directories() {
    local i source_dir target_dir source_cache_dir target_cache_dir

    for i in "${!TASK_IDS[@]}"; do
        source_dir="${TASK_SOURCE[$i]}"
        target_dir="${TASK_TARGET[$i]}"
        source_cache_dir="$(cache_dir_for_path "$source_dir")"
        target_cache_dir="$(cache_dir_for_path "$target_dir")"
        prepare_task_caches "$source_dir" "$target_dir" "$source_cache_dir" "$target_cache_dir"
    done

    touch "${CACHE_ROOT%/}/.complete"
}

validate_cache_run() {
    local i source_cache_dir target_cache_dir
    if [[ ! -f "${CACHE_ROOT%/}/.complete" ]]; then
        echo "ERROR: Cache run is incomplete or invalid: $CACHE_ROOT" >&2
        return 1
    fi

    for i in "${!TASK_IDS[@]}"; do
        source_cache_dir="$(cache_dir_for_path "${TASK_SOURCE[$i]}")"
        target_cache_dir="$(cache_dir_for_path "${TASK_TARGET[$i]}")"
        if [[ ! -f "${source_cache_dir%/}/file_index.txt" || ! -f "${target_cache_dir%/}/file_index.txt" ]]; then
            echo "ERROR: Cache run is missing a snapshot required by task '${TASK_IDS[$i]}'" >&2
            return 1
        fi
    done
}

# -------------------------------
# FULL DRYRUN (duplicate + conflict + orphan)
# accepts: SOURCE, TARGET, SOURCE_CACHE_DIR, TARGET_CACHE_DIR, TASK_ID, ACTIONS
# -------------------------------
run_dryrun_full() {
    local SOURCE="$1"
    local TARGET="$2"
    local SOURCE_CACHE_DIR="$3"
    local TARGET_CACHE_DIR="$4"
    local TASK_ID="$5"
    local ACTIONS="$6"

    local outdir
    outdir=$(make_output_dir "${OUTPUT_ROOT}/${TASK_ID}")

    local logdir="$outdir/dryrunfull_logs"
    mkdir -p "$logdir"

    local csv="$logdir/DryRunFull_$(timestamp).csv"
    echo "TaskId,Status,Action,TargetPath,SourcePath,TargetHash,SourceHash,Size" > "$csv"

    echo "Running FULL DRYRUN for task '$TASK_ID'"
    echo "Source: $SOURCE"
    echo "Target: $TARGET"
    echo "Output: $csv"

    local source_cachefile="${SOURCE_CACHE_DIR%/}/file_index.txt"
    local target_cachefile="${TARGET_CACHE_DIR%/}/file_index.txt"
    echo "Source index ready: $source_cachefile"
    echo "Target index ready: $target_cachefile"
    
    while IFS='|' read -r _ target_file target_hash size; do
        relpath="${target_file#$TARGET/}"
        base="${relpath##*/}"
        ext="${relpath##*.}"
        key="${base}"
        source_record="$(lookup_source_file "$key" "$source_cachefile")"

        if [[ -n "$source_record" ]]; then
            IFS='|' read -r _ source_file source_hash _ <<< "$source_record"

            if [[ "$target_hash" == "$source_hash" ]]; then
                status="Identical"
            else
                status="Conflict"
            fi
        else
            status="Orphan"
            source_file=""
            source_hash=""
        fi

        action="$(action_for_status "$ACTIONS" "$status")"
        echo "[$TASK_ID] $status -> $action: $relpath"
        echo "$TASK_ID,$status,$action,$relpath,$source_file,$target_hash,$source_hash,$size" >> "$csv"

    done < "$target_cachefile"

    echo "DryRunFull for '$TASK_ID' complete."
}

# -------------------------------
# REALRUN FROM DRY-RUN CSV
# accepts: log_csv, TARGET, OUTDIR, TASK_ID
# -------------------------------
run_realrun_from_log() {
    local log_csv="$1"
    local TARGET="$2"
    local outdir="$3"
    local TASK_ID="$4"

    if [[ ! -f "$log_csv" ]]; then
        echo "ERROR: DryRun log not found: $log_csv"
        exit 1
    fi

    mkdir -p "$outdir"
    local libdir="$outdir/lib"
    mkdir -p "$libdir"

    local logdir="$outdir/logs"
    mkdir -p "$logdir"

    local csv="$logdir/ExecutionLog_FromLog_$(timestamp).csv"
    echo "TaskId,Status,Action,OriginalPath,NewPath,TargetHash,Result" > "$csv"

    echo "Running REALRUN (from log) for target: $TARGET"
    echo "Log: $log_csv"

    tail -n +2 "$log_csv" | while IFS=',' read -r csv_task_id status action targetpath sourcepath target_hash source_hash size; do
        [[ "$csv_task_id" == "$TASK_ID" ]] || continue
        [[ "$action" == "skip" ]] && { echo "$TASK_ID,$status,$action,$targetpath,,$target_hash,Skipped" >> "$csv"; continue; }

        target_file="$TARGET/$targetpath"
        if [[ ! -f "$target_file" ]]; then
            echo "$TASK_ID,$status,$action,$targetpath,,$target_hash,MissingTarget" >> "$csv"
            continue
        fi

        case "$action" in
            delete)
                rm "$target_file"
                echo "$TASK_ID,$status,$action,$targetpath,,$target_hash,Deleted" >> "$csv"
                ;;
            soft-delete)
                destination="$outdir/soft-delete/$targetpath"
                mkdir -p "$(dirname "$destination")"
                mv "$target_file" "$destination"
                echo "$TASK_ID,$status,$action,$targetpath,$destination,$target_hash,Moved" >> "$csv"
                ;;
            move)
                base="${targetpath##*/}"
                ext="${base##*.}"
                destination_dir="$outdir/lib/$ext"
                mkdir -p "$destination_dir"
                destination="$destination_dir/$base"
                counter=1
                while [[ -e "$destination" ]]; do
                    destination="$destination_dir/${base%.*}_$counter.${base##*.}"
                    counter=$((counter + 1))
                done
                mv "$target_file" "$destination"
                echo "$TASK_ID,$status,$action,$targetpath,$destination,$target_hash,Moved" >> "$csv"
                ;;
            *)
                echo "$TASK_ID,$status,$action,$targetpath,,$target_hash,InvalidAction" >> "$csv"
                ;;
        esac
    done

    echo "RealRunFromLog complete."
}
