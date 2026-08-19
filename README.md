chmod +x src/reposync.sh

chmod +x operation/dryrun.sh

chmod +x operation/realrun.sh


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
    reposync.sh
    reposync.config
  operation/
    dryrun.sh
    realrun.sh
  Logs/

## Usage

### Dry Run
Shows what would change without modifying files.

    ./operation/dryrun.sh

### Real Run (Library Mode)
Instead of deleting files missing in source:

- Moves them to `output/lib/<extension>/`
- If identical file exists in lib → deletes from target
- If different → moves with incrementing suffix

Run:

    ./operation/realrun.sh

## Config
Edit `src/reposync.config`:

    SOURCE="/path/to/source"
    TARGET="/path/to/target"
    OUTPUT_ROOT="/path/to/output"
    ENABLE_CSV_LOG=true

## Output
Each run creates:

    RepoSync_YYYY-MM-DD_HH-MM-SS/
        lib/
        DryRun.csv or ExecutionLog.csv
