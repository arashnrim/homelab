#!/bin/bash
#
# Tests orbstack-watchdog.sh with a fake orbctl and a fake clock. It never touches the real
# OrbStack, and takes about a minute.
#   scripts/tests/orbstack-watchdog.sh [path to the script to test]
# shellcheck disable=SC2016  # the fake orbctl expands the code given to it in single quotes
set -u

script=${1:-$(cd "$(dirname "$0")/.." && pwd)/orbstack-watchdog.sh}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0

mkdir "$work/bin"
cat >"$work/bin/date" <<'FAKE'
#!/bin/bash
# `date +%s` reads the fake clock; log timestamps are fixed.
[ "$1" = +%s ] && exec cat "$WORK/clock"
echo "2000-01-01 00:00:00"
FAKE
cat >"$work/orbctl" <<'FAKE'
#!/bin/bash
# Prints $WORK/status, or runs $WORK/on-status or $WORK/on-start when the test wrote one.
if [ "$1" = start ]; then
  echo start >>"$WORK/starts"
  [ -f "$WORK/on-start" ] && . "$WORK/on-start"
  echo Running >"$WORK/status"
else
  [ -f "$WORK/on-status" ] && . "$WORK/on-status"
  cat "$WORK/status"
fi
FAKE
chmod +x "$work/bin/date" "$work/orbctl"
export WORK=$work PATH=$work/bin:$PATH
export ORBCTL=$work/orbctl CONFIG_DIR=$work/config LOG_FILE=$work/log TMPDIR=$work
export STATUS_TIMEOUT=1 START_TIMEOUT=1 KILL_GRACE=1

fresh() {
  echo "$1:"
  rm -rf "$work/config" "$work/log" "$work/starts" "$work/on-status" "$work/on-start"
  ORBCTL=$work/orbctl
  echo 1000000 >"$work/clock"
  echo Running >"$work/status"
}
status() { echo "$1" >"$work/status"; }
check() { "$script" 2>/dev/null; }
minutes() { local i; for ((i = 0; i < $1; i++)); do echo $(($(cat "$work/clock") + 60)) >"$work/clock"; check; done; }
starts() { if [ -f "$work/starts" ]; then wc -l <"$work/starts" | tr -d ' '; else echo 0; fi; }
logged() { cat "$work/log" 2>/dev/null | grep -c "$1"; }
is() {
  if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1: got '$2', expected '$3'"; failures=$((failures + 1)); fi
}
fails() { echo 'echo boom; exit 1' >"$work/on-start"; }

fresh "Leaves OrbStack alone"
minutes 3; is "while running" "$(starts)" 0
status Starting; minutes 3; is "while starting" "$(starts)" 0
status Stopped; minutes 1; status Running; minutes 1; status Stopped; minutes 1
is "after a short stop" "$(starts)" 0
status Running; minutes 1; status Stopped; minutes 1; status Starting; minutes 1; status Stopped; minutes 1
is "when Starting comes between two stops" "$(starts)" 0

fresh "Recovers"
status Stopped; minutes 2; is "starts on the second check" "$(starts) $(cat "$work/status")" "1 Running"
minutes 2; is "forgets the start once it has stayed up" "$(ls "$work/config")" ""

fresh "Warning before the status"
echo "echo warning: something >&2" >"$work/on-status"; status Stopped; minutes 2
is "still recovers" "$(starts)" 1

fresh "Backs off"
status Stopped; fails
at=(); for ((m = 1; m <= 100; m++)); do before=$(starts); minutes 1; [ "$(starts)" != "$before" ] && at+=("$m"); done
is "waits 2, 4, 8, 16, 30, 30 minutes" "${at[*]}" "2 4 8 16 32 62 92"

fresh "Keeps the wait through unclear checks"
status Stopped; fails; minutes 32; before=$(starts)
echo 'echo garbage' >"$work/on-status"; status ""; minutes 1
rm "$work/on-status"; status Stopped; minutes 10
is "an unknown status" "$(starts)" "$before"
echo 'sleep 5' >"$work/on-status"; minutes 1; rm "$work/on-status"; minutes 5
is "a timeout" "$(starts)" "$before"
status Starting; minutes 1; status Stopped; minutes 5
is "Starting" "$(starts)" "$before"
minutes 10; is "still tries again when the wait is over" "$(starts)" $((before + 1))

fresh "Slow failed start"
status Stopped
echo 'echo $(($(cat "$WORK/clock") + 120)) >"$WORK/clock"; exit 1' >"$work/on-start"
minutes 2; minutes 1; is "the wait counts from the end of the start" "$(starts)" 1
minutes 1; is "then tries again" "$(starts)" 2

fresh "Crash loop"
status Stopped; minutes 2; status Stopped; minutes 1; is "a crash right after a start waits" "$(starts)" 1
minutes 1; is "then starts again" "$(starts)" 2
status Stopped; minutes 3; is "the next wait is longer" "$(starts)" 2
minutes 1; is "and ends" "$(starts)" 3

# SECONDS is real time: a stuck command may take the limit (1 s) plus the grace periods.
stuck() {
  fresh "Stuck command: $1"
  echo "$2" >"$work/on-status"
  SECONDS=0; minutes 1; is "a status check ends in time" "$((SECONDS <= 4))" 1
  rm "$work/on-status"; status Stopped; echo "$2" >"$work/on-start"
  SECONDS=0; minutes 2; is "a start ends in time" "$((SECONDS <= 5)) $(starts)" "1 1"
  is "is logged as a timeout" "$(logged 'orbctl start: timed out')" 1
}
stuck "hangs" 'exec sleep 20'
stuck "ignores SIGALRM" 'trap "" ALRM; for i in $(seq 200); do sleep 0.1; done; exit'
stuck "ignores SIGALRM and SIGTERM" 'trap "" ALRM TERM; for i in $(seq 200); do sleep 0.1; done; exit'

fresh "Child that keeps the output open"
echo 'sleep 20 &' >"$work/on-status"
SECONDS=0; minutes 1; is "doesn't delay the check" "$((SECONDS <= 2))" 1
rm "$work/on-status"; status Stopped; echo 'sleep 20 & echo $! >"$WORK/child"' >"$work/on-start"
minutes 2; is "a child of start is left running" "$(kill -0 "$(cat "$work/child")" 2>/dev/null && echo yes)" yes
kill "$(cat "$work/child")"

fresh "Pause"
mkdir -p "$work/config"; touch "$work/config/paused"
status Stopped; minutes 5; is "prevents starts" "$(starts)" 0
rm "$work/config/paused"; minutes 2; is "resuming starts it" "$(starts)" 1
fresh "Pause during a status check"
status Stopped; minutes 1; echo 'touch "$WORK/config/paused"' >"$work/on-status"; minutes 1
is "prevents the start" "$(starts)" 0
fresh "Pause after failures"
status Stopped; fails; minutes 32; touch "$work/config/paused"; minutes 1; rm "$work/config/paused" "$work/on-start"
before=$(starts); minutes 2; is "clears the wait" "$(starts)" $((before + 1))

for bad in "" "x" "1 2" "08 09 1 1" "1 0 0 999999999999999999999" '1 0 0 a[$(touch pwned)]'; do
  fresh "State file: '$bad'"
  mkdir -p "$work/config"; echo "$bad" >"$work/config/state"
  status Stopped; minutes 2; is "still recovers" "$(starts)" 1
done
fresh "State file: next start far in the future"
mkdir -p "$work/config"; echo "0 0 1 99999999999" >"$work/config/state"
status Stopped; minutes 31; is "waits 30 minutes at most" "$(starts)" 1

fresh "Missing orbctl"
ORBCTL=$work/missing; minutes 4; is "a short problem isn't logged" "$(logged 'No clear status')" 0
minutes 1; is "logged after 5 minutes" "$(logged 'cannot run .*No such file')" 1
minutes 59; is "not every minute" "$(logged 'No clear status')" 1
minutes 1; is "but every hour" "$(logged 'No clear status')" 2

fresh "Log size"
head -c 300000 /dev/zero | tr '\0' x >"$work/log"; status Stopped; minutes 2
is "a big log is rotated" "$(($(wc -c <"$work/log") < 1000)) $(wc -c <"$work/log.old" | tr -d ' ')" "1 300000"
is "no temporary files are left" "$(find "$work" -name "orbstack-watchdog.*")" ""

echo
if [ "$failures" = 0 ]; then echo "All passed"; else echo "$failures failed"; exit 1; fi
