#!/bin/bash
#
# Tests the alerts and guards of backup-sync.sh with fake rclone and curl commands. It backs up
# nothing and pings nobody. Each case gets a new
# directory inside one temporary directory, and the scripts see that as their home.
#   scripts/tests/backup-alerts.sh
# shellcheck disable=SC2016  # the settings are expanded by the script, not here
set -u

scripts=$(cd "$(dirname "$0")/.." && pwd)
root=$(mktemp -d "${TMPDIR:-/tmp}/backup-alerts.XXXXXX") || exit 1
failures=0
cases=0
url=https://monitor.invalid/ping

# The scripts put the system directories first in PATH, so exported functions stand in for the commands.
rclone() {
  if [ "$1" = lsf ]; then ls -A "$2"; return; fi
  echo "$*" >>"$WORK/rclone"
  if [ -f "$WORK/hang" ]; then touch "$WORK/started"; sleep 3; fi
  [ ! -f "$WORK/rclone-fails" ]
}
curl() { sed 's/^url = //; s/"//g' >>"$WORK/pings"; }
export -f rclone curl

fresh() { # title [no-url]
  echo "$1:"
  cases=$((cases + 1))
  export WORK=$root/$cases
  home=$WORK/home
  lock=$home/.local/state/backup-sync/photos.lock
  mkdir -p "$home/.config/backup-sync/photos" "$WORK/photos" "$WORK/empty"
  echo x >"$WORK/photos/a.jpg"
  source_is "$WORK/photos"
  [ "${2:-}" = no-url ] || echo "$url" >"$home/.config/backup-sync/photos/heartbeat-url"
}
source_is() { printf 'SOURCE="%s"\nDEST="remote:Photos"\n' "$1" >"$home/.config/backup-sync/photos/config"; }
setting() { echo "$1" >>"$home/.config/backup-sync/photos/config"; }
is() { # what expected actual
  if [ "$2" = "$3" ]; then echo "  ok: $1"; else echo "  FAILED: $1: expected '$2', got '$3'"; failures=$((failures + 1)); fi
}
run() { local script=$1; shift; HOME=$home bash "$scripts/$script" "$@" >"$WORK/out" 2>&1; echo $?; }
pings() { cat "$WORK/pings" 2>/dev/null; }
synced() { if [ -f "$WORK/rclone" ]; then echo yes; else echo no; fi; }
stopped() { # script args...: stop it while rclone runs
  local script=$1 pid i
  shift
  touch "$WORK/hang"
  HOME=$home bash "$scripts/$script" "$@" >"$WORK/out" 2>&1 &
  pid=$!
  for ((i = 0; i < 50; i++)); do [ -f "$WORK/started" ] && break; sleep 0.1; done
  kill "$pid"
  wait "$pid" 2>/dev/null
}

fresh "success"; is "exit code" 0 "$(run backup-sync.sh photos)"; is ping "$url/0" "$(pings)"
is "leaves no lock" no "$(if [ -e "$lock" ]; then echo yes; else echo no; fi)"
fresh "rclone fails"; touch "$WORK/rclone-fails"; is "exit code" 1 "$(run backup-sync.sh photos)"; is ping "$url/1" "$(pings)"
fresh "stopped halfway"; stopped backup-sync.sh photos; is ping "$url/1" "$(pings)"
fresh "dry run"; is "exit code" 0 "$(run backup-sync.sh --dry-run photos)"; is ping "" "$(pings)"
fresh "no URL" no-url; is "exit code" 0 "$(run backup-sync.sh photos)"; is ping "" "$(pings)"
is "says so" 1 "$(grep -c 'nobody is alerted' "$WORK/out")"

fresh "arguments"
is "exit code" 0 "$(run backup-sync.sh photos)"
is "syncs to Latest, keeping old versions" \
  "sync $WORK/photos remote:Photos/Latest --backup-dir remote:Photos/$(date +%F) --log-level INFO --stats-one-line --stats 0" \
  "$(cat "$WORK/rclone")"
for dir in empty missing; do
  fresh "$dir source"; source_is "$WORK/$dir"
  is "exit code" 2 "$(run backup-sync.sh photos)"; is synced no "$(synced)"; is ping "$url/2" "$(pings)"
done
fresh "unknown job"; is "exit code" 2 "$(run backup-sync.sh nope)"; is synced no "$(synced)"
fresh "job name with a slash"; is "exit code" 2 "$(run backup-sync.sh ../photos)"; is synced no "$(synced)"

fresh "BEFORE makes the first export"; source_is "$WORK/empty"
setting 'BEFORE="echo x >\"$WORK/empty/export\""'
is "exit code" 0 "$(run backup-sync.sh photos)"; is synced yes "$(synced)"; is ping "$url/0" "$(pings)"
fresh "BEFORE fails"; setting 'BEFORE="exit 7"'
is "exit code" 1 "$(run backup-sync.sh photos)"; is synced no "$(synced)"; is ping "$url/1" "$(pings)"
fresh "BEFORE, dry run"; setting 'BEFORE="touch \"$WORK/ran\""'
is "exit code" 0 "$(run backup-sync.sh --dry-run photos)"; is "not run" no "$(if [ -e "$WORK/ran" ]; then echo yes; else echo no; fi)"
fresh "LOG_FILE"; setting 'LOG_FILE="$HOME/logs/photos.log"'
is "exit code" 0 "$(run backup-sync.sh photos)"; is "logs there" 1 "$(grep -c 'Sync finished' "$home/logs/photos.log")"; is "prints nothing" "" "$(cat "$WORK/out")"

fresh "already running"; mkdir -p "$lock"; echo $$ >"$lock/pid"
is "exit code" 2 "$(run backup-sync.sh photos)"; is synced no "$(synced)"; is ping "" "$(pings)"
is "leaves the other run's lock" $$ "$(cat "$lock/pid")"
fresh "stale lock"; mkdir -p "$lock"; echo 99999999 >"$lock/pid"
is "exit code" 0 "$(run backup-sync.sh photos)"; is synced yes "$(synced)"

echo
echo "Test files are in $root"
if [ "$failures" -eq 0 ]; then echo "All passed"; else echo "$failures failed"; exit 1; fi
