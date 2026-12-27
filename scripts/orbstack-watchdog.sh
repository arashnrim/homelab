#!/bin/bash
#
# Starts OrbStack again when its engine has stopped, e.g. after a crash at login.
# launchd runs this every minute (launchd/local.orbstack-watchdog.plist).
#
# It acts only after two checks in a row find the engine stopped, so it stays out of the way
# of restarts and updates. After each start it waits 2, 4, 8, 16, then 30 minutes before the
# next one, and starts over from 2 once the engine has stayed up for that long. It never
# touches an engine that is running, even one that doesn't respond.
#
#   touch ~/.config/orbstack-watchdog/paused    # keep OrbStack stopped on purpose
#   rm ~/.config/orbstack-watchdog/paused       # watch it again
#
# Tests: scripts/tests/orbstack-watchdog.sh
set -u

orbctl=${ORBCTL:-/usr/local/bin/orbctl}
config_dir=${CONFIG_DIR:-$HOME/.config/orbstack-watchdog}
log_file=${LOG_FILE:-$HOME/Library/Logs/orbstack-watchdog.log}
status_timeout=${STATUS_TIMEOUT:-10}
start_timeout=${START_TIMEOUT:-120}
kill_grace=${KILL_GRACE:-5}
max_wait=1800
state_file=$config_dir/state   # "<checks in a row: stopped> <checks in a row: unclear> <starts> <time of the next start>"

log() {
  if [ "$(wc -c 2>/dev/null <"$log_file" || echo 0)" -gt 262144 ]; then mv -f "$log_file" "$log_file.old"; fi
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$log_file"
}

save() { echo "$stopped $unclear $starts $next_start" >"$state_file"; }

# run_orbctl <seconds> <arguments>: sets $code (124 means it took too long), $output, and $answer,
# the last line of the output, in case orbctl prints a warning first.
# macOS has no `timeout`, and orbctl ignores SIGALRM, so a separate process stops it: SIGTERM,
# then SIGKILL. Output goes to a file, so a leftover child can't keep this script waiting. Only
# orbctl itself is stopped, never its children, since `start` may still be booting the engine.
run_orbctl() {
  local seconds=$1
  shift
  # shellcheck disable=SC2016  # $ belongs to Perl here
  /usr/bin/perl -e '
    my ($seconds, $grace, $out, @command) = @ARGV;
    my $pid = fork;
    exit 125 unless defined $pid;
    if (!$pid) {
      open STDOUT, ">", $out;
      open STDERR, ">&", \*STDOUT;
      exec { $command[0] } @command;
      syswrite STDERR, "cannot run $command[0]: $!\n";
      exec "/bin/sh", "-c", "exit 127";
    }
    sub ended {
      my $deadline = time + shift;
      while (1) {
        return 1 if waitpid($pid, 1) == $pid;
        return 0 if time >= $deadline;
        select undef, undef, undef, 0.05;
      }
    }
    exit($? & 127 ? 128 + ($? & 127) : $? >> 8) if ended($seconds);
    kill "TERM", $pid;
    ended($grace) or kill("KILL", $pid), ended($grace);
    exit 124;
  ' "$seconds" "$kill_grace" "$output_file" "$orbctl" "$@"
  code=$?
  answer=$(tail -n 1 "$output_file")
  output=$(head -c 500 "$output_file" | tr '\n' ' ' | sed 's/ *$//')
}

describe() { if [ "$code" = 124 ]; then echo "timed out; ${output:-no output}"; else echo "exit $code; ${output:-no output}"; fi; }

mkdir -p "$config_dir" "$(dirname "$log_file")" || exit 1
output_file=$(mktemp "${TMPDIR:-/tmp}/orbstack-watchdog.XXXXXX") || exit 1
trap 'rm -f "$output_file"' EXIT

if [ -e "$config_dir/paused" ]; then
  rm -f "$state_file"
  exit 0
fi

stopped=0 unclear=0 starts=0 next_start=0
if [ -f "$state_file" ]; then
  number='(0|[1-9][0-9]{0,11})'
  line=$(head -n 1 "$state_file")
  if [[ $line =~ ^$number\ $number\ $number\ $number$ ]]; then
    read -r stopped unclear starts next_start <<<"$line"
  else
    log "Ignoring an unreadable state file"
  fi
fi
# A clock that was set back must not turn into a long wait.
now=$(date +%s)
[ "$next_start" -gt $((now + max_wait)) ] && next_start=$((now + max_wait))

run_orbctl "$status_timeout" status

if [ "$code" = 0 ] && [ "$answer" = Running ]; then
  # Keep the wait until the engine has outlasted it, so one that keeps crashing isn't restarted nonstop.
  if [ "$now" -ge "$next_start" ]; then rm -f "$state_file"; else stopped=0 unclear=0 && save; fi
  exit 0
fi

# "Stopped" is the only answer to act on. Anything else, such as "Starting", an error, or a
# timeout, breaks the row but keeps the wait. It's logged after 5 minutes, then once an hour.
if [ "$answer" != Stopped ] || [ "$code" = 124 ]; then
  stopped=0 unclear=$((unclear + 1))
  [ $((unclear % 60)) -eq 5 ] && log "No clear status for $unclear checks in a row (orbctl status: $(describe))"
  save
  exit 0
fi

stopped=$((stopped + 1)) unclear=0
if [ "$stopped" -lt 2 ] || [ "$now" -lt "$next_start" ]; then
  save
  exit 0
fi

# It may have been paused while the status check ran.
if [ -e "$config_dir/paused" ]; then
  rm -f "$state_file"
  exit 0
fi

log "OrbStack is stopped; starting it"
run_orbctl "$start_timeout" start
result=$(describe)
run_orbctl "$status_timeout" status

starts=$((starts + 1)) stopped=0
wait_seconds=$((starts < 5 ? 60 << starts : max_wait))
next_start=$(($(date +%s) + wait_seconds))   # counted from now, since a failed start can take minutes
if [ "$code" = 0 ] && [ "$answer" = Running ]; then
  log "OrbStack is running again"
  save
  exit 0
fi
stopped=1
log "Start failed ($starts in a row); next try in $((wait_seconds / 60)) min (orbctl start: $result; status: $(describe))"
save
exit 1
