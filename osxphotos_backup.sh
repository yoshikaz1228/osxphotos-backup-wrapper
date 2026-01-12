#!/bin/bash

# ==============================================================================
# Script Name: osxphotos_backup.sh
# Description: A wrapper script for osxphotos to perform Full or Incremental backups.
#              Supports splitting full backups by month to prevent memory issues.
#
# Usage:       ./osxphotos_backup.sh [OPTIONS]
# Options:
#   --full              Perform a full backup (split by month)
#   --check, --dry-run  Run in dry-run mode (no files written)
#   --dest <path>       Specify destination directory
#   --help              Show this help message
#
# Requirements: 'osxphotos' must be installed (pip install osxphotos)
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Default Configuration (Overridable via Environment Variables)
# ------------------------------------------------------------------------------

# Destination Directory (Can be overridden by --dest argument)
BACKUP_DEST="${BACKUP_DEST:-./photos_backup}"

# Log File Path
LOG_FILE="${LOG_FILE:-$HOME/osxphotos_backup.log}"

# Path to osxphotos executable (Auto-detected if not set)
OSXPHOTOS_BIN="${OSXPHOTOS_BIN:-$(command -v osxphotos)}"

# Start year for Full Backup scanning
START_YEAR="${START_YEAR:-2000}"

# Incremental backup range (e.g., "2w" for 2 weeks)
INCREMENTAL_RANGE="2w"

# ------------------------------------------------------------------------------
# 2. Function Definitions
# ------------------------------------------------------------------------------

log_msg() {
    local timestamp
    timestamp=$(date "+%Y-%m-%d %H:%M:%S")
    echo "[$timestamp] $1" | tee -a "$LOG_FILE"
}

show_usage() {
    echo "Usage: $(basename "$0") [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --full              Perform a full backup (split by month from $START_YEAR)"
    echo "  --check, --dry-run  Simulate the export without writing files"
    echo "  --dest <path>       Specify destination directory (Default: $BACKUP_DEST)"
    echo "  --help              Show this help message"
    exit 0
}

check_dependency() {
    if [ -z "$OSXPHOTOS_BIN" ]; then
        echo "Error: 'osxphotos' command not found."
        echo "Please install it using: pipx install osxphotos (or pip install osxphotos)"
        exit 1
    fi
}

# ------------------------------------------------------------------------------
# 3. Argument Parsing
# ------------------------------------------------------------------------------

MODE_FULL=0
MODE_CHECK=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --full)
            MODE_FULL=1
            shift
            ;;
        --check|--dry-run)
            MODE_CHECK=1
            shift
            ;;
        --dest)
            BACKUP_DEST="$2"
            shift 2
            ;;
        --help)
            show_usage
            ;;
        *)
            echo "Unknown option: $1"
            show_usage
            ;;
    esac
done

# ------------------------------------------------------------------------------
# 4. Mode Setup
# ------------------------------------------------------------------------------

if [ $MODE_FULL -eq 1 ]; then
    RANGE_MSG="FULL SCAN (Split by Month from $START_YEAR)"
    LOG_PREFIX_RANGE="[FULL]"
else
    RANGE_MSG="INCREMENTAL (Last $INCREMENTAL_RANGE)"
    LOG_PREFIX_RANGE="[INC]"
fi

if [ $MODE_CHECK -eq 1 ]; then
    ACTION_MSG="*** DRY RUN (CHECK ONLY) ***"
    DRY_RUN_FLAG="--dry-run"
    LOG_PREFIX_ACTION="[DRY]"
else
    ACTION_MSG="EXECUTE (Write to Disk)"
    DRY_RUN_FLAG=""
    LOG_PREFIX_ACTION="[EXEC]"
fi

LOG_PREFIX="${LOG_PREFIX_RANGE}${LOG_PREFIX_ACTION}"

# ------------------------------------------------------------------------------
# 5. Initialization & Safety Checks
# ------------------------------------------------------------------------------

check_dependency

log_msg "=== Start: $LOG_PREFIX ==="
log_msg "Mode: $RANGE_MSG / $ACTION_MSG"
log_msg "Destination: $BACKUP_DEST"

# Check destination availability
if [ $MODE_CHECK -eq 0 ]; then
    # Try creating the directory if it doesn't exist
    if [ ! -d "$BACKUP_DEST" ]; then
        log_msg "Creating destination directory..."
        mkdir -p "$BACKUP_DEST"
    fi

    # Verify write permission
    if [ ! -w "$BACKUP_DEST" ]; then
        log_msg "Error: Destination directory is not writable or does not exist."
        exit 1
    fi
fi

# Trap Ctrl+C
trap 'log_msg "!!! User Aborted !!!"; exit 130' SIGINT

# ------------------------------------------------------------------------------
# 6. Core Backup Function
# ------------------------------------------------------------------------------

run_osxphotos() {
    local FILTER_ARGS="$1"
    local MSG_SUFFIX="$2"
    
    log_msg "   >>> Processing chunk: $MSG_SUFFIX"

    "$OSXPHOTOS_BIN" export "$BACKUP_DEST" \
        --update \
        --download-missing \
        --export-by-date \
        --touch-file \
        --sidecar xmp \
        $FILTER_ARGS \
        $HIDDEN_FLAG \
        $DRY_RUN_FLAG \
        --verbose 2>&1 | tee -a "$LOG_FILE"
    
    return ${PIPESTATUS[0]}
}

# ------------------------------------------------------------------------------
# 7. Main Loop
# ------------------------------------------------------------------------------

GLOBAL_EXIT_CODE=0

for TYPE in "Regular" "Hidden"; do
    
    if [ "$TYPE" == "Hidden" ]; then
        HIDDEN_FLAG="--hidden"
        LABEL="Hidden Photos"
    else
        HIDDEN_FLAG=""
        LABEL="Regular Photos"
    fi

    log_msg "--- Category: $LABEL ($ACTION_MSG) ---"

    if [ $MODE_FULL -eq 1 ]; then
        # === FULL MODE: Loop by month ===
        
        CURRENT_DATE="${START_YEAR}-01-01"
        END_DATE=$(date -v+1d +%Y-%m-%d) # Tomorrow

        while [[ "$CURRENT_DATE" < "$END_DATE" ]]; do
            # Calculate next month (macOS BSD date specific)
            NEXT_DATE=$(date -j -v+1m -f "%Y-%m-%d" "$CURRENT_DATE" "+%Y-%m-%d")
            
            # Clip to End Date
            if [[ "$NEXT_DATE" > "$END_DATE" ]]; then
                NEXT_DATE="$END_DATE"
            fi

            DATE_FILTER="--from-date $CURRENT_DATE --to-date $NEXT_DATE"
            
            run_osxphotos "$DATE_FILTER" "$CURRENT_DATE to $NEXT_DATE"
            RET=$?

            if [ $RET -ne 0 ]; then
                log_msg "Error: Failed at chunk $CURRENT_DATE. Continuing..."
                GLOBAL_EXIT_CODE=1
            fi

            CURRENT_DATE="$NEXT_DATE"
        done

    else
        # === INCREMENTAL MODE: Last 2 weeks ===
        
        TIME_FILTER="--added-in-last $INCREMENTAL_RANGE"
        
        run_osxphotos "$TIME_FILTER" "Last $INCREMENTAL_RANGE"
        RET=$?

        if [ $RET -ne 0 ]; then
             log_msg "Error: Failed incremental backup for $LABEL"
             GLOBAL_EXIT_CODE=1
        fi
    fi

done

# ------------------------------------------------------------------------------
# 8. Completion
# ------------------------------------------------------------------------------

if [ $GLOBAL_EXIT_CODE -eq 0 ]; then
    log_msg "=== Completed Successfully: $LOG_PREFIX ==="
else
    log_msg "=== Finished with ERRORS: $LOG_PREFIX ==="
    log_msg "Please check the log file: $LOG_FILE"
fi

exit $GLOBAL_EXIT_CODE
