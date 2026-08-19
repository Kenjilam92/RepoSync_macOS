# ...existing code...
#!/usr/bin/env bash
# Simple parser for reposync.config TASKS and cache helpers.
# Usage: source this file then call load_config "$CONFIG_FILE"

load_config() {
  local cfg="$1"
  if [[ -z "$cfg" || ! -f "$cfg" ]]; then
    echo "ERROR: load_config requires existing config file path" >&2
    return 1
  fi
  # shellcheck disable=SC1090
  source "$cfg"

  # ensure arrays exist
  TASK_IDS=()
  TASK_SOURCE=()
  TASK_TARGET=()
  TASK_ACTIONS=()

  for entry in "${TASKS[@]:-}"; do
    IFS=';' read -r -a parts <<< "$entry"
    local id="" src="" tgt="" actions=""
    for p in "${parts[@]}"; do
      key="${p%%=*}"
      val="${p#*=}"
      case "$key" in
        id) id="$val" ;;
        SOURCE) src="$val" ;;
        TARGET) tgt="$val" ;;
        ACTIONS) actions="$val" ;;
      esac
    done
    TASK_IDS+=("$id")
    TASK_SOURCE+=("$src")
    TASK_TARGET+=("$tgt")
    TASK_ACTIONS+=("${actions:-Identical:skip,Conflict:skip,Orphan:skip}")
  done

  # default CACHE_ROOT if not set
  CACHE_ROOT="${CACHE_ROOT:-${OUTPUT_ROOT:-./output}/cache}"
}

task_index_for_id() {
  local id="$1"
  local i
  for i in "${!TASK_IDS[@]}"; do
    [[ "${TASK_IDS[$i]}" == "$id" ]] && { printf '%s\n' "$i"; return 0; }
  done
  return 1
}

# Compute a file-index cache directory for a path.  A directory has the same
# cache entry whether it is used as a source or as a target by another task.
cache_dir_for_path() {
  local key="$1"
  local root="${CACHE_ROOT:-./cache}"
  while [[ "$key" != "/" && "$key" == */ ]]; do
    key="${key%/}"
  done
  # normalize and hash key to safe dir name
  local hash
  if command -v shasum >/dev/null 2>&1; then
    hash="$(printf '%s' "$key" | shasum -a 1 | awk '{print $1}')"
  else
    hash="$(printf '%s' "$key" | openssl sha1 | awk '{print $2}')"
  fi
  printf '%s\n' "${root}/path-${hash}"
}

# Compute the source file-index cache directory for a task (0-based).
cache_dir_for_task_index() {
  local idx="$1"
  cache_dir_for_path "${TASK_SOURCE[$idx]}"
}
# ...existing code...
