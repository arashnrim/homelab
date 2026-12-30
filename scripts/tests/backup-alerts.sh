#!/bin/bash
#
# Tests the alerts and guards of backup-sync.sh and backup-paperless.sh with fake rclone,
# docker and curl commands. It backs up nothing and pings nobody. Each case gets a new
# directory inside one temporary directory, and the scripts see that as their home.
#   scripts/tests/backup-alerts.sh
set -u

scripts=$(cd "$(dirname "$0")/.." && pwd)
root=$(mktemp -d "${TMPDIR:-/tmp}/backup-alerts.XXXXXX") || exit 1
failures=0
cases=0
url=https://monitor.invalid/ping

# The scripts put the system directories first in PATH, so exported functions stand in for the commands.
rclone() {
  echo "$*" >>"$WORK/rclone"
  if [ -f "$WORK/hang" ]; then touch "$WORK/started"; sleep 3; fi
  [ ! -f "$WORK/rclone-fails" ]
}
curl() { sed 's/^url = //; s/"//g' >>"$WORK/pings"; }
docker() {
  case "$1" in
    info) [ ! -f "$WORK/docker-down" ] ;;
    inspect) echo true ;;
    exec) [ ! -f "$WORK/export-fails" ] ;;
  esac
}
export -f rclone curl docker

fresh() { # title [no-url]
  echo "$1:"
  cases=$((cases + 1))
  export WORK=$root/$cases
  home=$WORK/home
  mkdir -p "$home/.config/backup-sync/photos" "$home/.config/backup-paperless" "$WORK/photos" "$WORK/empty" "$WORK/export"
  echo x >"$WORK/photos/a.jpg"
  source_is "$WORK/photos"
  printf 'DEST="remote:Paperless"\nEXPORT_DIR="%s"\nDOCKER=docker\n' "$WORK/export" >"$home/.config/backup-paperless/config"
  [ "${2:-}" = no-url ] && return
  echo "$url" >"$home/.config/backup-sync/photos/heartbeat-url"
  echo "$url" >"$home/.config/backup-paperless/heartbeat-url"
}
source_is() { printf 'SOURCE="%s"\nDEST="remote:Photos"\n' "$1" >"$home/.config/backup-sync/photos/config"; }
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

for t in "backup-sync.sh photos" "paperless/backup-paperless.sh"; do
  # shellcheck disable=SC2086  # $t is the script and its argument
  {
    fresh "$t, success"; is "exit code" 0 "$(run $t)"; is ping "$url/0" "$(pings)"
    fresh "$t, rclone fails"; touch "$WORK/rclone-fails"; is "exit code" 1 "$(run $t)"; is ping "$url/1" "$(pings)"
    fresh "$t, stopped halfway"; stopped $t; is ping "$url/1" "$(pings)"
    fresh "$t, dry run"; is "exit code" 0 "$(run $t --dry-run)"; is ping "" "$(pings)"
    fresh "$t, no URL" no-url; is "exit code" 0 "$(run $t)"; is ping "" "$(pings)"
    is "says so" 1 "$(grep -c 'nobody is alerted' "$WORK/out")"
  }
done

fresh "backup-sync, arguments"
is "exit code" 0 "$(run backup-sync.sh photos)"
is "syncs to Latest, keeping old versions" \
  "sync $WORK/photos remote:Photos/Latest --backup-dir remote:Photos/$(date +%F) --log-level INFO --stats-one-line --stats 0" \
  "$(cat "$WORK/rclone")"
for dir in empty missing; do
  fresh "backup-sync, $dir source"; source_is "$WORK/$dir"
  is "exit code" 2 "$(run backup-sync.sh photos)"; is synced no "$(synced)"; is ping "$url/2" "$(pings)"
done
fresh "backup-sync, unknown job"; is "exit code" 2 "$(run backup-sync.sh nope)"; is synced no "$(synced)"
fresh "backup-sync, job name with a slash"; is "exit code" 2 "$(run backup-sync.sh ../photos)"; is synced no "$(synced)"

fresh "backup-paperless, export fails"; touch "$WORK/export-fails"
is "exit code" 1 "$(run paperless/backup-paperless.sh)"; is synced no "$(synced)"; is ping "$url/1" "$(pings)"
fresh "backup-paperless, Docker down"; touch "$WORK/docker-down"
is "exit code" 2 "$(run paperless/backup-paperless.sh)"; is ping "$url/2" "$(pings)"
fresh "backup-paperless, already running"
lock=$home/.local/state/backup-paperless/lock
mkdir -p "$lock"; echo $$ >"$lock/pid"
is "exit code" 2 "$(run paperless/backup-paperless.sh)"; is ping "" "$(pings)"
is "leaves the other run's lock" $$ "$(cat "$lock/pid")"

echo
echo "Test files are in $root"
if [ "$failures" -eq 0 ]; then echo "All passed"; else echo "$failures failed"; exit 1; fi
