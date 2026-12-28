#!/usr/bin/env bash
#
# backup-paperless: exports Paperless-ngx documents and copies the export somewhere safe.
# Install it on your PATH without the extension, e.g. ~/.local/bin/backup-paperless.
#
# backup-homelab already captures Paperless's database and volumes (for a full restore).
# This is the other half: Paperless's own document_exporter, which writes plain files plus
# a manifest. That export can be read without Paperless and imported into any later version
# with document_importer.
#
# What it does:
#   1. Runs `document_exporter` inside the Paperless container, into its export directory.
#      The exporter only rewrites files that changed, so repeat runs are quick.
#   2. Syncs the export directory on the host to $DEST/Latest with rclone. Files that the
#      sync would change or delete are moved to $DEST/<YYYY-MM-DD> first, so earlier
#      versions are kept (turn off with DATED_VERSIONS=0).
#
# The host export directory is found from the container's mounts (the one mounted at
# CONTAINER_EXPORT_DIR); set EXPORT_DIR to override.
#
# Runs on Linux and macOS (bash 3.2+). Needs: docker, rclone.
#
# Usage: backup-paperless [--dry-run] [--config FILE]
#   --dry-run   show what would be exported and synced, change nothing
#
# Config (first found): --config, $BACKUP_PAPERLESS_CONFIG,
#   ~/.config/backup-paperless/config, /etc/backup-paperless.conf
#
# Exit codes: 0 = all good, 1 = export or sync failed, 2 = could not run.
#
# Alerts: a run ends by sending its exit code to the heartbeat monitor whose ping URL is
# in HEARTBEAT_FILE. The monitor alerts on a failure, and when no ping arrives in time.

set -uo pipefail
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

###
# Defaults (override in the config file)
###

CONTAINER="paperless"                           # name of the Paperless web/app container
CONTAINER_EXPORT_DIR="/usr/src/paperless/export" # export directory inside the container
EXPORT_DIR=""        # same directory on the host; empty = read it from the container's mounts
EXPORTER_ARGS=()     # extra document_exporter flags, e.g. (--delete) to drop files of deleted documents
DEST=""              # rclone destination, e.g. "backup-server:/srv/paperless"; required
DATED_VERSIONS=1     # 1 = keep changed/deleted files in $DEST/<YYYY-MM-DD>
RCLONE_FLAGS=()      # extra flags for rclone, e.g. (--bwlimit 20M)
HEARTBEAT_FILE="$HOME/.config/backup-paperless/heartbeat-url" # file holding a ping URL; the exit code is
                     # added as "/0", "/1" or "/2". The URL is a secret. No file = no alerts.
LOG_FILE=""          # append all output to this file (needed under launchd, which keeps none)
DOCKER=""            # docker command; default: "docker" as root/macOS, "sudo docker" otherwise
LOCK_DIR="$HOME/.local/state/backup-paperless/lock"

###
# Arguments and config
###

DRY_RUN=0
CONFIG="${BACKUP_PAPERLESS_CONFIG:-}"

usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --config) CONFIG="${2:?--config needs a file}"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

if [ -z "$CONFIG" ]; then
    for f in "$HOME/.config/backup-paperless/config" /etc/backup-paperless.conf; do
        if [ -f "$f" ]; then CONFIG="$f"; break; fi
    done
fi
if [ -n "$CONFIG" ]; then
    # shellcheck source=/dev/null
    . "$CONFIG" || { echo "Could not read config $CONFIG" >&2; exit 2; }
fi

# Interactive dry runs stay on the terminal; everything else goes to LOG_FILE if set.
if [ -n "$LOG_FILE" ] && [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$(dirname "$LOG_FILE")" && exec >> "$LOG_FILE" 2>&1
fi

if [ -z "$DOCKER" ]; then
    if [ "$(uname -s)" = Linux ] && [ "$(id -u)" -ne 0 ]; then DOCKER="sudo docker"; else DOCKER="docker"; fi
fi

log() { printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2"; }
die() { log '✗' "$1"; exit 2; }
d() { $DOCKER "$@"; }

HEARTBEAT=0
[ "$DRY_RUN" -eq 1 ] || HEARTBEAT=1
FINISHED=0 # 1 once the run got to its end, so that being killed never counts as a success
LOCKED=0

heartbeat() { # exit code
    local code="$1" url
    [ "$HEARTBEAT" -eq 1 ] || return 0
    if [ ! -s "$HEARTBEAT_FILE" ]; then log '!' "No heartbeat URL in $HEARTBEAT_FILE, so nobody is alerted if this fails"; return 0; fi
    if [ "$code" -eq 0 ] && [ "$FINISHED" -eq 0 ]; then code=1; fi
    url=$(head -n 1 "$HEARTBEAT_FILE" | tr -d '[:space:]')
    # The URL goes in over stdin, so it shows up in neither the process list nor the log.
    printf 'url = "%s/%s"\n' "${url%/}" "$code" | curl -fsS -m 10 --retry 3 -o /dev/null -K - 2>/dev/null ||
        log '!' "Could not reach the heartbeat monitor (curl exited $?)"
}

cleanup() {
    local rc=$?
    [ "$LOCKED" -eq 0 ] || rm -rf "$LOCK_DIR"
    heartbeat "$rc"
}
trap cleanup EXIT

###
# Checks
###

[ -n "$DEST" ] || die "DEST is not set (see --help)"
command -v rclone >/dev/null || die "rclone not found"
d info >/dev/null 2>&1 || die "docker is not reachable with: $DOCKER"
[ "$(d inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null)" = true ] \
    || die "container $CONTAINER is not running"

if [ -z "$EXPORT_DIR" ]; then
    EXPORT_DIR=$(d inspect -f '{{range .Mounts}}{{if eq .Destination "'"$CONTAINER_EXPORT_DIR"'"}}{{.Source}}{{end}}{{end}}' "$CONTAINER")
    [ -n "$EXPORT_DIR" ] || die "$CONTAINER has nothing mounted at $CONTAINER_EXPORT_DIR; set EXPORT_DIR or CONTAINER_EXPORT_DIR"
fi
[ -d "$EXPORT_DIR" ] || die "export directory $EXPORT_DIR does not exist on this host"

LATEST="${DEST%/}/Latest"
DATED="${DEST%/}/$(date +%F)"
SYNC_ARGS=(sync "$EXPORT_DIR" "$LATEST" --log-level INFO --stats-one-line --stats 0)
[ "$DATED_VERSIONS" = 1 ] && SYNC_ARGS+=(--backup-dir "$DATED")
SYNC_ARGS+=(${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"})

if [ "$DRY_RUN" -eq 1 ]; then
    log i "Container:  $CONTAINER (export at $CONTAINER_EXPORT_DIR)"
    log i "Export dir: $EXPORT_DIR ($(du -sh "$EXPORT_DIR" 2>/dev/null | cut -f1))"
    log i "Sync to:    $LATEST$([ "$DATED_VERSIONS" = 1 ] && echo ", earlier versions to $DATED")"
    log i "Changes the sync would make (export not refreshed in a dry run):"
    rclone "${SYNC_ARGS[@]}" --dry-run 2>&1 | grep -E 'NOTICE|Skipped|ERROR' | sed 's/^/    /'
    log i "(dry run, nothing changed)"
    exit 0
fi

mkdir -p "$(dirname "$LOCK_DIR")"
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    pid=$(cat "$LOCK_DIR/pid" 2>/dev/null || true)
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        HEARTBEAT=0 # the run in progress reports for itself
        die "another run is in progress (pid $pid)"
    fi
    log '!' "Removing stale lock from pid ${pid:-unknown}"
    rm -rf "$LOCK_DIR" && mkdir "$LOCK_DIR" || die "could not take lock $LOCK_DIR"
fi
LOCKED=1
echo $$ > "$LOCK_DIR/pid"

###
# Run
###

log i "Exporting documents from $CONTAINER"
if d exec "$CONTAINER" document_exporter "$CONTAINER_EXPORT_DIR" ${EXPORTER_ARGS[@]+"${EXPORTER_ARGS[@]}"}; then
    # du can be refused (e.g. macOS privacy protection under launchd); size is just a nicety.
    size=$(du -sh "$EXPORT_DIR" 2>/dev/null | cut -f1)
    log '✓' "Export finished${size:+ ($size)}"
else
    # Do not sync a half-written export over a good copy.
    log '✗' "Export failed; not syncing"
    exit 1
fi

log i "Syncing $EXPORT_DIR to $LATEST"
if rclone "${SYNC_ARGS[@]}"; then
    log '✓' "Backup finished"
    FINISHED=1
else
    log '✗' "Sync failed"
    exit 1
fi
