#!/usr/bin/env bash
#
# backup-sync: mirrors one large directory to an rclone destination, keeping replaced files.
# Install it on your PATH without the extension, e.g. ~/.local/bin/backup-sync.
#
# For data that is too big to go into every backup-homelab snapshot, e.g. a photo library or
# a file share. Each directory is a job with its own config.
#
# What it does: syncs $SOURCE to $DEST/Latest with rclone. Files that the sync would change or
# delete are moved to $DEST/<YYYY-MM-DD> first, so earlier versions are kept. Nothing prunes
# those dated directories.
#
# Runs on Linux and macOS (bash 3.2+). Needs: rclone.
#
# Usage: backup-sync [--dry-run] JOB
#   --dry-run   show what would be synced, change nothing
#
# Config: ~/.config/backup-sync/JOB/config, sourced as bash. It sets SOURCE and DEST, and
# optionally RCLONE_FLAGS (an array).
#
# Exit codes: 0 = all good, 1 = sync failed, 2 = could not run.
#
# Alerts: a run ends by sending its exit code to the heartbeat monitor whose ping URL is in
# ~/.config/backup-sync/JOB/heartbeat-url. No file = no alerts.

set -uo pipefail
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; }

DRY_RUN=0
JOB=""
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
        *) [ -z "$JOB" ] || { echo "Only one job at a time" >&2; exit 2; }; JOB="$1" ;;
    esac
    shift
done
case "$JOB" in ""|.*|*/*) echo "Name one job, e.g. backup-sync photos" >&2; exit 2 ;; esac

JOB_DIR="$HOME/.config/backup-sync/$JOB"
HEARTBEAT_FILE="$JOB_DIR/heartbeat-url"

log() { printf '%s [%s] %s\n' "$(date '+%F %T')" "$JOB" "$*"; }
die() { log "[✗] $*"; exit 2; }

FINISHED=0 # 1 once the run got to its end, so that being killed never counts as a success

heartbeat() { # exit code
    local code="$1" url
    [ "$DRY_RUN" -eq 0 ] || return 0
    if [ ! -s "$HEARTBEAT_FILE" ]; then log "[!] No heartbeat URL in $HEARTBEAT_FILE, so nobody is alerted if this fails"; return 0; fi
    if [ "$code" -eq 0 ] && [ "$FINISHED" -eq 0 ]; then code=1; fi
    url=$(head -n 1 "$HEARTBEAT_FILE" | tr -d '[:space:]')
    # The URL goes in over stdin, so it shows up in neither the process list nor the log.
    printf 'url = "%s/%s"\n' "${url%/}" "$code" | curl -fsS -m 10 --retry 3 -o /dev/null -K - 2>/dev/null ||
        log "[!] Could not reach the heartbeat monitor (curl exited $?)"
}
trap 'heartbeat $?' EXIT

SOURCE=""
DEST=""
RCLONE_FLAGS=()
# shellcheck source=/dev/null
. "$JOB_DIR/config" || die "Could not read $JOB_DIR/config"
if [ -z "$SOURCE" ] || [ -z "$DEST" ]; then die "SOURCE and DEST must be set in $JOB_DIR/config"; fi
command -v rclone >/dev/null || die "rclone not found"
# An empty source is more likely a missing mount than a wish to empty the mirror.
[ -n "$(ls -A "$SOURCE" 2>/dev/null)" ] || die "$SOURCE is missing or empty; not syncing"

ARGS=(sync "$SOURCE" "${DEST%/}/Latest" --backup-dir "${DEST%/}/$(date +%F)" --log-level INFO --stats-one-line --stats 0)
[ "$DRY_RUN" -eq 0 ] || ARGS+=(--dry-run)

log "[i] Syncing $SOURCE to ${DEST%/}/Latest"
if ! rclone "${ARGS[@]}" ${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"}; then
    log "[✗] Sync failed"
    exit 1
fi
log "[✓] Sync finished"
FINISHED=1
