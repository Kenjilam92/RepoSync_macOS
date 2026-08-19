chmod +x operation/dryrun.sh
chmod +x operation/realrun.sh
chmod +x operation/cleanupTarget.sh


# RepoSync (macOS Edition)

RepoSync is a macOS folder synchronization tool using `rsync`.  
This version includes a library-based RealRun mode that preserves deleted files.

## Requirements
- macOS 10.7+
- bash (built-in)
- rsync (built-in)

## Project Structure
RepoSync_macOS/
  src/
    reposync.sh          # reusable sync functions
    config_parser.sh     # reusable configuration functions
  operation/
    reposync.config      # runtime task configuration
    cache.sh             # cache-only entry point
    compare.sh           # compare cached snapshots
    dryrun.sh            # dry-run entry point
    realrun.sh           # real-run entry point
    cleanupTarget.sh     # cleanup entry point

## Usage

### Dry Run

Compares snapshots and writes one action-plan CSV per task. Without an argument,
it first creates a new cache run. It never changes a target directory.

    ./operation/dryrun.sh

Reuse a completed cache run instead:

    ./operation/dryrun.sh ./output/cache/2026-08-19_11-30-00

### Cache only

Creates a timestamped snapshot of every unique directory used as a source or
target. A shared path is indexed once, including when it is a target in one
task and a source in another.

    ./operation/cache.sh

### Compare only

Uses a completed cache run to create dry-run CSV plans without accessing any
source or target drive. With no cache path, it first creates a new cache run.

    ./operation/compare.sh ./output/cache/2026-08-19_11-30-00

### Real Run

Runs one previously exported plan. Sources do not need to be connected: the plan
contains all comparison data, and real-run uses only the configured target.

    ./operation/realrun.sh <task-id> /path/to/DryRunFull_*.csv

For example:

    ./operation/realrun.sh photos_mac1 ./output/photos_mac1/dryrunfull_logs/DryRunFull_2026-08-19_10-00-00.csv

## Config
Edit `operation/reposync.config`:

    TASKS=(
      "id=photos;SOURCE=/path/to/source;TARGET=/path/to/target;ACTIONS=Identical:skip,Conflict:skip,Orphan:skip"
    )
    CACHE_ROOT="./output/cache"
    OUTPUT_ROOT="/path/to/output"
    ENABLE_CSV_LOG=true

`ACTIONS` is configured independently for each task. Valid actions are `skip`,
`move`, `delete`, and `soft-delete`. Omit `ACTIONS` to make every status `skip`.

## Execution workflow

1. **Cache all directories.** `cache.sh` snapshots every unique source and
   target from every task into `CACHE_ROOT/<timestamp>/`. A snapshot records
   each file's base name, full path, SHA-256 hash, and size. A shared directory
   is indexed once whether it is used as a source, target, or both.
2. **Compare snapshots.** `compare.sh <cache-run>` compares only cached files.
   It does not read either drive, so both may be disconnected after caching.
   With no cache-run argument, `compare.sh` and `dryrun.sh` first run phase 1.
3. **Export the action plan.** Each task receives a `DryRunFull_*.csv` containing
   the comparison status and the configured action for every target file.
4. **Execute only on real-run.** Real-run consumes one CSV and performs only the
   actions in its `Action` column. It does not recalculate comparison results or
   require the source directory.

Every cache run is immutable and marked complete only after every task's source
and target has been cached. Run `cache.sh` again whenever directories change.

## Comparison statuses

| Status | Meaning |
| --- | --- |
| `Identical` | A source file with the same base name was found and both SHA-256 hashes match. |
| `Conflict` | A source file with the same base name was found, but its SHA-256 hash differs. |
| `Orphan` | No source file with the target file's base name was found. |

Files are matched by base name, not by relative path. If source directories can
contain duplicate base names, the first indexed match is used.

## Actions

| Action | Real-run behavior |
| --- | --- |
| `skip` | Leaves the target file unchanged. |
| `delete` | Permanently deletes the target file. |
| `move` | Moves the target file into `output/<task-id>/lib/<extension>/`; a numeric suffix prevents collisions. |
| `soft-delete` | Moves the target file into `output/<task-id>/soft-delete/`, preserving its target-relative path. |

## Output structure

    output/
      <task-id>/
        dryrunfull_logs/
          DryRunFull_<timestamp>.csv       # immutable dry-run action plan
        logs/
          ExecutionLog_FromLog_<timestamp>.csv  # real-run result log
        lib/<extension>/                   # files moved by the `move` action
        soft-delete/                       # files moved by `soft-delete`
    cache/
      <timestamp>/                         # one complete cache execution
        .complete                          # signals every snapshot is available
        path-<hash>/
          file_index.txt                   # source/target snapshot shared by path

The dry-run CSV columns are `TaskId`, `Status`, `Action`, `TargetPath`,
`SourcePath`, `TargetHash`, `SourceHash`, and `Size`. The execution log records
what real-run actually did, including missing targets and invalid actions.
