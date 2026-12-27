#!/bin/bash
#
# Starts OrbStack again when its engine has stopped, e.g. after a crash at login.
# launchd runs this every minute (launchd/local.orbstack-watchdog.plist).
#
# It acts only after two checks in a row find the engine stopped, so it stays out of the way
# of restarts and updates. When starting fails, it waits longer before each new try, up to
# 30 minutes. It never touches an engine that is running, even one that doesn't respond.
#
#   touch ~/.config/orbstack-watchdog/paused    # keep OrbStack stopped on purpose
#   rm ~/.config/orbstack-watchdog/paused       # watch it again
set -u

orbctl=${ORBCTL:-/usr/local/bin/orbctl}
config_dir=${CONFIG_DIR:-$HOME/.config/orbstack-watchdog}
log_file=${LOG_FILE:-$HOME/Library/Logs/orbstack-watchdog.log}
state_file=$config_dir/state   # "<checks that found it stopped> <failed starts> <time of the next try>"

log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$log_file"; }

# macOS has no `timeout` command.
with_timeout() { /usr/bin/perl -e 'alarm shift; exec @ARGV or exit 127' "$@"; }

mkdir -p "$config_dir" "$(dirname "$log_file")"

if [ -e "$config_dir/paused" ]; then
  rm -f "$state_file"
  exit 0
fi

# Only a clear "Stopped" counts. "Starting", errors, and timeouts are left alone.
if [ "$(with_timeout 10 "$orbctl" status 2>/dev/null)" != Stopped ]; then
  rm -f "$state_file"
  exit 0
fi

seen=0 failed=0 next_try=0
[ -f "$state_file" ] && read -r seen failed next_try <"$state_file"
seen=$((seen + 1))
now=$(date +%s)

if [ "$seen" -lt 2 ] || [ "$now" -lt "$next_try" ]; then
  echo "$seen $failed $next_try" >"$state_file"
  exit 0
fi

log "OrbStack is stopped; starting it"
output=$(with_timeout 120 "$orbctl" start 2>&1)
if [ "$(with_timeout 10 "$orbctl" status 2>/dev/null)" = Running ]; then
  log "OrbStack is running again"
  rm -f "$state_file"
  exit 0
fi

failed=$((failed + 1))
wait_minutes=$((failed < 5 ? 1 << failed : 30))
log "Start failed ($failed in a row); next try in $wait_minutes min. orbctl said: ${output:-nothing}"
echo "$seen $failed $((now + wait_minutes * 60))" >"$state_file"
exit 1
