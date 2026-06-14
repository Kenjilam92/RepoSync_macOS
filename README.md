chmod +x src/reposync.sh

chmod +x operation/dryrun.sh

chmod +x operation/realrun.sh



# RepoSync (macOS Edition)

RepoSync is a macOS folder mirroring tool using `rsync`.  
It replaces the Windows Robocopy version while keeping the same project structure.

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

### Real Run
Performs actual sync (deletes files in target that are not in source).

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
        DryRun.csv or ExecutionLog.csv
