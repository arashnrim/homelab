#!/usr/bin/env bash
#
# backup-homelab: non-interactive backups of the Docker services on one host.
# Install it on your PATH without the extension, e.g. ~/.local/bin/backup-homelab.
#
# What it captures:
#   - Database dumps from running database containers, taken while they run:
#       Postgres (pg_dump, one file per database, plus the accounts from pg_dumpall),
#       MariaDB/MySQL (mariadb-dump/mysqldump --single-transaction),
#       MongoDB (mongodump --archive --gzip). Credentials are read from the container's
#       own environment *inside* the container, so they never pass through this script.
#     The data directories of those containers are not archived (the dump replaces them).
#   - Every other Docker volume and bind mount of every container (running or stopped),
#     minus caches (Redis/Valkey) and anything excluded in the config.
#     SQLite files found inside are copied with sqlite's online `.backup` and stored in
#     place of the live files, so the archive is consistent and a plain `tar -x` restores it.
#   - EXTRA_PATHS from the config (directories only).
#   - COMMANDS from the config: apps outside Docker that have their own backup command.
#   - Container metadata (docker ps / inspect / volume ls) for reference when restoring.
#
# Output: $STAGING/<YYYY-MM-DD_HHMMSS>/{db,volumes,paths,commands,meta}/ plus manifest.tsv, then
# copied with rclone to $DEST/<host>/<YYYY-MM-DD_HHMMSS>/. Old runs are pruned only after
# a fully successful run.
#
# Runs on Linux and macOS (bash 3.2+). Needs: docker, rclone (if DEST is set), zstd
# (optional on the host; falls back to the helper image).
#
# Usage: backup-homelab [--dry-run] [--no-upload] [--only PATTERN] [--config FILE]
#
# Exit codes: 0 = all good, 1 = some items failed (see manifest.tsv), 2 = could not run.
#
# Alerts: a full run ends by sending its exit code to the heartbeat monitor whose ping URL is
# in HEARTBEAT_FILE. The monitor alerts on a failure, and when no ping arrives in time.

set -uo pipefail
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

###
# Defaults (override in the config file)
###

HOST=$(hostname -s)
STAGING="$HOME/.local/state/homelab-backup"
DEST=""            # rclone destination root, e.g. "backup-server:/srv/backups" or "/srv/backups"; empty = keep local only
KEEP_DAYS=14       # prune runs older than this many days...
KEEP_MIN=3         # ...but always keep at least this many runs
KEEP_LOCAL=1       # runs to keep in $STAGING after a successful upload
EXTRA_PATHS=()     # extra directories to archive, e.g. (/path/to/config /path/to/data)
EXCLUDE_PATHS=()   # bind-mount sources to skip; shell globs, e.g. ("/path/to/big/media" "/path/to/share/*")
EXCLUDE_VOLUMES=() # volume names to skip; shell globs, e.g. ("*model-cache*")
EXCLUDE_WITHIN=()  # sub-paths to skip inside one item, as "item:relative/path"; item is a volume name
                   # or a directory as listed by --dry-run, e.g. ("app_data:cache" "/path/to/dir:tmp")
COMMANDS=()        # app backup commands, as "name|file|command"; {} in the command becomes the path to write,
                   # e.g. ("myapp|myapp.zip|/path/to/myapp backup --output {}")
COMMAND_TIMEOUT=900 # seconds before a command is stopped, so a stuck one cannot block every later backup
RCLONE_FLAGS=()    # extra flags for rclone
HEARTBEAT_FILE="$HOME/.config/homelab-backup/heartbeat-url" # file holding a ping URL; the exit code is added as
                   # "/0", "/1" or "/2". The URL is a secret, so it has a file of its own. No file = no alerts.
LOG_FILE=""        # append all output to this file (for schedulers that do not capture it, e.g. launchd)
DOCKER=""        # docker command; default: "docker" as root/macOS, "sudo docker" otherwise
HELPER_IMAGE="homelab-backup-helper:1"
HELPER_BASE="alpine:3"

# Always skipped: kernel/runtime paths and sockets that are not data.
BUILTIN_EXCLUDE_PATHS=(/proc /proc/* /sys /sys/* /dev /dev/* /run /run/* /var/run /var/run/*
    /etc/localtime /etc/timezone /etc/hostname /etc/hosts /etc/resolv.conf)

###
# Arguments and config
###

DRY_RUN=0
UPLOAD=1
ONLY=""
CONFIG="${HOMELAB_BACKUP_CONFIG:-}"

usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --no-upload) UPLOAD=0 ;;
        --only) ONLY="${2:?--only needs a pattern}"; shift ;;
        --config) CONFIG="${2:?--config needs a file}"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

if [ -z "$CONFIG" ]; then
    for f in "$HOME/.config/homelab-backup/config" /etc/homelab-backup.conf; do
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

###
# Helpers
###

log() { printf '%s [%s] %s\n' "$(date '+%F %T')" "$HOST" "$*"; }
d() { $DOCKER "$@"; }

# Only a full run counts for the monitor: a partial one must not hide a missing backup.
HEARTBEAT=0
if [ "$DRY_RUN" -eq 0 ] && [ "$UPLOAD" -eq 1 ] && [ -z "$ONLY" ]; then HEARTBEAT=1; fi
FINISHED=0 # 1 once the run got to its end, so that being killed never counts as a success

heartbeat() { # exit code
    local code="$1" url
    [ "$HEARTBEAT" -eq 1 ] || return 0
    if [ ! -s "$HEARTBEAT_FILE" ]; then log "[!] No heartbeat URL in $HEARTBEAT_FILE, so nobody is alerted if backups fail"; return 0; fi
    if [ "$code" -eq 0 ] && [ "$FINISHED" -eq 0 ]; then code=1; fi
    url=$(head -n 1 "$HEARTBEAT_FILE" | tr -d '[:space:]')
    # The URL goes in over stdin, so it shows up in neither the process list nor the log.
    printf 'url = "%s/%s"\n' "${url%/}" "$code" | curl -fsS -m 10 --retry 3 -o /dev/null -K - 2>/dev/null ||
        log "[!] Could not reach the heartbeat monitor (curl exited $?)"
}

WORK=""
LOCK="$STAGING/.lock"

cleanup() {
    local rc=$?
    [ -z "$WORK" ] || rm -rf "$WORK"
    if [ -f "$LOCK/pid" ] && [ "$(cat "$LOCK/pid")" = "$$" ]; then rm -rf "$LOCK"; fi
    heartbeat "$rc"
}
trap cleanup EXIT

FAILED=0
STAMP=$(date +%Y-%m-%d_%H%M%S)
OUT="$STAGING/$STAMP"
MANIFEST="$OUT/manifest.tsv"

record() { # status kind name file
    local bytes=0
    [ -f "$OUT/$4" ] && bytes=$(wc -c < "$OUT/$4" | tr -d ' ')
    printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$bytes" >> "$MANIFEST"
    if [ "$1" = ok ]; then log "[✓] $2 $3 -> $4 ($bytes bytes)"; else FAILED=1; log "[✗] $2 $3: $1"; fi
}

matches_any() { # value pattern...
    local v="$1" p; shift
    for p in "$@"; do
        # shellcheck disable=SC2254
        case "$v" in $p) return 0 ;; esac
    done
    return 1
}

wanted() { [ -z "$ONLY" ] || matches_any "$1" "*${ONLY}*"; }

safe_name() { printf '%s' "$1" | sed 's|^/||; s|[^A-Za-z0-9._-]|_|g'; }

if command -v zstd >/dev/null 2>&1; then
    compress() { zstd -q -T0 -6; }
    test_zst() { zstd -q -t "$1"; }
    zstd_tail() { zstd -dc "$1" | tail -c 2000; }
else
    compress() { d run --rm -i "$HELPER_IMAGE" zstd -q -T0 -6; }
    test_zst() { d run --rm -i "$HELPER_IMAGE" zstd -q -t < "$1"; }
    zstd_tail() { d run --rm -i "$HELPER_IMAGE" sh -c 'zstd -dc | tail -c 2000' < "$1"; }
fi

ensure_helper() {
    d image inspect "$HELPER_IMAGE" >/dev/null 2>&1 && return 0
    log "[i] Building helper image $HELPER_IMAGE from $HELPER_BASE"
    printf 'FROM %s\nRUN apk add --no-cache sqlite tar zstd\n' "$HELPER_BASE" | d build -q -t "$HELPER_IMAGE" - >/dev/null
}

db_kind() { # image -> pg|mysql|mongo|""
    case "$1" in
        *postgres*|*pgvector*|*postgis*|*timescale*) echo pg ;;
        *mariadb*|*mysql*) echo mysql ;;
        *mongo*) echo mongo ;;
        *) echo "" ;;
    esac
}

is_cache() { case "$1" in *redis*|*valkey*|*memcached*|*keydb*) return 0 ;; esac; return 1; }

###
# Dumps (all run inside the database container)
###

# Postgres: one dump per database, so that one can be restored without touching the others in the
# same container. Accounts belong to the whole server, so they get a file of their own.
# The database name goes in through PGDATABASE, which takes it literally ("-d" would parse it).
# shellcheck disable=SC2016
PG_LIST='exec psql -X -At -U "${POSTGRES_USER:-postgres}" -d postgres \
    -c "select datname from pg_database where datallowconn and not datistemplate order by datname"'
# shellcheck disable=SC2016
PG_ROLES='exec pg_dumpall -U "${POSTGRES_USER:-postgres}" --globals-only'
# shellcheck disable=SC2016
PG_DUMP='export PGDATABASE="$1"; exec pg_dump -U "${POSTGRES_USER:-postgres}" --create --clean --if-exists'

# Root if the container knows the root password, otherwise the app user and its database.
# The password goes into a temporary option file inside the container, not onto a command line.
# shellcheck disable=SC2016
MYSQL_DUMP='
set -u
P="${MYSQL_ROOT_PASSWORD:-${MARIADB_ROOT_PASSWORD:-}}"
if [ -n "$P" ]; then U=root; SCOPE="--all-databases"
else U="${MYSQL_USER:-${MARIADB_USER:-}}"; P="${MYSQL_PASSWORD:-${MARIADB_PASSWORD:-}}"
     SCOPE="--databases ${MYSQL_DATABASE:-${MARIADB_DATABASE:-}}"; fi
DUMP=$(command -v mariadb-dump || command -v mysqldump) || { echo "no dump tool" >&2; exit 1; }
# MySQL'"'"'s mysqldump only: skip GTID state, which needs extra privileges and breaks loading into a fresh server.
GTID=""; "$DUMP" --help 2>/dev/null | grep -q -- "--set-gtid-purged" && GTID="--set-gtid-purged=OFF"
CNF=$(mktemp); chmod 600 "$CNF"
# Quoted and escaped: option files treat # as a comment and \ as an escape.
printf "[client]\nuser=%s\npassword=\"%s\"\n" "$U" "$(printf %s "$P" | sed '"'"'s/\\/\\\\/g; s/"/\\"/g'"'"')" > "$CNF"
"$DUMP" --defaults-extra-file="$CNF" --single-transaction --routines --events --triggers --no-tablespaces $GTID $SCOPE
RC=$?; rm -f "$CNF"; exit $RC'

# The password goes into a temporary --config file inside the container.
# shellcheck disable=SC2016
MONGO_DUMP='
set -u
if [ -n "${MONGO_INITDB_ROOT_USERNAME:-}" ]; then
    CFG=$(mktemp); chmod 600 "$CFG"
    printf "password: '\''%s'\''\n" "$(printf %s "$MONGO_INITDB_ROOT_PASSWORD" | sed "s/'\''/'\'''\''/g")" > "$CFG"
    mongodump --quiet --archive --gzip --config="$CFG" -u "$MONGO_INITDB_ROOT_USERNAME" --authenticationDatabase admin
    RC=$?; rm -f "$CFG"; exit $RC
fi
exec mongodump --quiet --archive --gzip'

check_dump() { # rc kind name file expected-last-line; records the result
    if [ "$1" -ne 0 ]; then record "dump exited $1" "$2" "$3" "$4"
    elif test_zst "$OUT/$4" && zstd_tail "$OUT/$4" | grep -q "$5"; then record ok "$2" "$3" "$4"
    else record "verification failed (truncated dump?)" "$2" "$3" "$4"; fi
}

dump_pg() { # container
    local c="$1" list="$WORK/pg-databases" file db
    if ! d exec "$c" sh -c "$PG_LIST" > "$list" || [ ! -s "$list" ]; then
        record "could not list databases" db "$c" "db/$c"; return
    fi
    file="db/$c.roles.sql.zst"
    d exec "$c" sh -c "$PG_ROLES" | compress > "$OUT/$file"
    check_dump $? roles "$c" "$file" 'PostgreSQL database cluster dump complete'
    mkdir -p "$OUT/db/$c"
    while IFS= read -r db <&3; do
        file="db/$c/$(safe_name "$db")"
        while [ -e "$OUT/$file.pg.sql.zst" ]; do file="${file}_"; done # "a b" and "a_b" are both "a_b" here
        file="$file.pg.sql.zst"
        d exec "$c" sh -c "$PG_DUMP" sh "$db" | compress > "$OUT/$file"
        check_dump $? db "$c/$db" "$file" 'PostgreSQL database dump complete'
    done 3< "$list"
}

dump_db() { # container kind
    local c="$1" kind="$2" file rc
    case "$kind" in
        pg) dump_pg "$c" ;;
        mysql)
            file="db/$c.mysql.sql.zst"
            d exec "$c" sh -c "$MYSQL_DUMP" | compress > "$OUT/$file"
            check_dump $? db "$c" "$file" 'Dump completed' ;;
        mongo)
            file="db/$c.mongo.archive.gz"
            d exec "$c" sh -c "$MONGO_DUMP" > "$OUT/$file"
            rc=$?
            if [ $rc -ne 0 ]; then record "dump exited $rc" db "$c" "$file"
            elif gzip -t "$OUT/$file"; then record ok db "$c" "$file"
            else record "verification failed (truncated dump?)" db "$c" "$file"; fi ;;
    esac
}

###
# Archives (volumes and directories), made inside the helper container
###

# /src is the source. SQLite files get an online `.backup` copy; the live file and its
# -wal/-shm/-journal are excluded and the copy is added at the same path instead.
# Extended attributes and sparse files (holes) are kept.
# GNU tar exit 1 ("file changed as we read it") is a warning, not a failure.
# shellcheck disable=SC2016
ARCHIVE='
set -u
mkdir -p /tmp/sq; : > /tmp/excl; : > /tmp/sqlist
# EXCLUDE_WITHIN entries for this item arrive as relative paths, one per line.
printf "%s\n" "${HB_EXCLUDE:-}" | while IFS= read -r x; do x=${x#./}; x=${x%/}; [ -n "$x" ] && printf "./%s\n" "$x"; done > /tmp/within
cat /tmp/within >> /tmp/excl
find /src -xdev -type f \( -name "*.db" -o -name "*.sqlite" -o -name "*.sqlite3" \) -size +0 2>/dev/null > /tmp/cands
while IFS= read -r f; do
    [ "$(head -c 15 "$f" 2>/dev/null)" = "SQLite format 3" ] || continue
    rel=${f#/src/}
    skip=0
    while IFS= read -r x; do x=${x#./}; case "$rel" in "$x"|"$x"/*) skip=1 ;; esac; done < /tmp/within
    [ "$skip" -eq 0 ] || continue
    mkdir -p "/tmp/sq/$(dirname "$rel")"
    # Back up to a fixed name first, so odd characters in $rel never reach the sqlite3 command line.
    rm -f /tmp/sq.tmp
    if sqlite3 "$f" ".timeout 20000" ".backup /tmp/sq.tmp" 2>/tmp/err \
       && [ "$(sqlite3 /tmp/sq.tmp "PRAGMA quick_check;" 2>&1)" = ok ] && mv /tmp/sq.tmp "/tmp/sq/$rel"; then
        chown "$(stat -c %u:%g "$f")" "/tmp/sq/$rel"; chmod "$(stat -c %a "$f")" "/tmp/sq/$rel"; touch -r "$f" "/tmp/sq/$rel"
        printf "./%s\n./%s-wal\n./%s-shm\n./%s-journal\n" "$rel" "$rel" "$rel" "$rel" >> /tmp/excl
        printf "%s\n" "$rel" >> /tmp/sqlist
        echo "    sqlite: consistent copy of $rel" >&2
    else
        rm -f "/tmp/sq/$rel"
        echo "    sqlite: could not copy $rel, archiving the live file instead: $(cat /tmp/err)" >&2
    fi
done < /tmp/cands
{ tar -C /src --numeric-owner --xattrs --sparse --anchored --no-wildcards -X /tmp/excl -cf - . -C /tmp/sq -T /tmp/sqlist
  echo $? > /tmp/tarrc; } | zstd -q -T0 -6 || exit 1
rc=$(cat /tmp/tarrc)
[ "$rc" -le 1 ] || { echo "    tar exited $rc" >&2; exit "$rc"; }
[ "$rc" -eq 0 ] || echo "    tar: some files changed while being read (normal for live data)" >&2
exit 0'

within_for() { # item -> its EXCLUDE_WITHIN relative paths, one per line
    local e
    for e in ${EXCLUDE_WITHIN[@]+"${EXCLUDE_WITHIN[@]}"}; do
        [ "${e%%:*}" = "$1" ] && printf '%s\n' "${e#*:}"
    done
    return 0
}

archive() { # kind(volume|path) source file
    local kind="$1" src="$2" file="$3" rc
    d run --rm --network none -e HB_EXCLUDE="$(within_for "$src")" -v "$src:/src" "$HELPER_IMAGE" sh -c "$ARCHIVE" > "$OUT/$file"
    rc=$?
    if [ $rc -ne 0 ]; then record "archive exited $rc" "$kind" "$src" "$file"; return; fi
    if test_zst "$OUT/$file"; then record ok "$kind" "$src" "$file"; else record "verification failed" "$kind" "$src" "$file"; fi
}

###
# App backup commands, run on the host
###

intact() { # file -> 0 if it is not empty and, for a known archive type, reads back cleanly
    [ -s "$1" ] || return 1
    case "$1" in
        *.zip) unzip -tqq "$1" >/dev/null ;;
        *.zst) test_zst "$1" ;;
        *.gz)  gzip -t "$1" ;;
    esac
}

run_command() { # name file command
    local name="$1" file="commands/$2" cmd="$3" rc
    local out='"$OUT_FILE"'
    cmd=${cmd//\{\}/$out}
    # perl's alarm survives exec, and is on both macOS and Debian (macOS has no timeout(1)).
    OUT_FILE="$OUT/$file" perl -e 'alarm shift; exec @ARGV or exit 127' "$COMMAND_TIMEOUT" sh -c "$cmd" \
        < /dev/null > "$WORK/command.log" 2>&1
    rc=$?
    # Its output is only worth keeping in the log when something went wrong.
    if [ $rc -ne 0 ]; then
        tail -n 20 "$WORK/command.log" | sed 's/^/    /'
        if [ $rc -eq 142 ]; then record "timed out after ${COMMAND_TIMEOUT}s" command "$name" "$file"
        else record "command exited $rc" command "$name" "$file"; fi
        return
    fi
    if intact "$OUT/$file"; then record ok command "$name" "$file"; else record "verification failed" command "$name" "$file"; fi
}

###
# Discovery
###

WORK=$(mktemp -d "${TMPDIR:-/tmp}/homelab-backup.XXXXXX")

d info >/dev/null 2>&1 || { log "[✗] Docker is not reachable with '$DOCKER'"; exit 2; }

: > "$WORK/dbs"; : > "$WORK/volumes"; : > "$WORK/paths"
for id in $(d ps -aq); do
    info=$(d inspect -f '{{.Name}}|{{.Config.Image}}|{{.State.Running}}' "$id") || continue
    name=${info%%|*}; name=${name#/}; rest=${info#*|}; image=${rest%%|*}; running=${rest##*|}
    kind=$(db_kind "$image")
    if [ -n "$kind" ] && [ "$running" = true ]; then
        printf '%s|%s\n' "$name" "$kind" >> "$WORK/dbs"
        continue # its data directory is covered by the dump
    fi
    is_cache "$image" && continue
    d inspect -f '{{range .Mounts}}{{printf "%s|%s|%s\n" .Type .Name .Source}}{{end}}' "$id" |
    while IFS='|' read -r type vname source; do
        case "$type" in
            volume) printf '%s\n' "$vname" >> "$WORK/volumes" ;;
            bind)   printf '%s\n' "$source" >> "$WORK/paths" ;;
        esac
    done
done
for p in ${EXTRA_PATHS[@]+"${EXTRA_PATHS[@]}"}; do printf '%s\n' "$p" >> "$WORK/paths"; done

is_dir() { if [ "$DOCKER" = docker ] || [ "$(id -u)" -eq 0 ]; then [ -d "$1" ]; else sudo test -d "$1"; fi; }

# Volumes: unique, minus excludes.
sort -u "$WORK/volumes" | while IFS= read -r v; do
    [ -n "$v" ] || continue
    matches_any "$v" ${EXCLUDE_VOLUMES[@]+"${EXCLUDE_VOLUMES[@]}"} && continue
    wanted "$v" && printf '%s\n' "$v"
done > "$WORK/volumes.final"

# Paths: directories only, minus excludes, minus anything inside another path already kept.
sort -u "$WORK/paths" | while IFS= read -r p; do
    [ -n "$p" ] || continue
    p=${p%/}
    matches_any "$p" "${BUILTIN_EXCLUDE_PATHS[@]}" ${EXCLUDE_PATHS[@]+"${EXCLUDE_PATHS[@]}"} && continue
    is_dir "$p" && printf '%s\n' "$p"
done | sort | awk 'last == "" || index($0, last "/") != 1 { print; last = $0 }' |
while IFS= read -r p; do wanted "$p" && printf '%s\n' "$p"; done > "$WORK/paths.final"

sort -u "$WORK/dbs" | while IFS= read -r line; do wanted "${line%%|*}" && printf '%s\n' "$line"; done > "$WORK/dbs.final"

for e in ${COMMANDS[@]+"${COMMANDS[@]}"}; do
    case "$e" in
        *"|"*"|"*"{}"*) ;;
        *) log "[✗] COMMANDS entry is not \"name|file|command with {}\": $e" >&2; exit 2 ;;
    esac
    rest=${e#*|}
    case "${rest%%|*}" in ""|*/*) log "[✗] COMMANDS entry needs a plain file name: $e" >&2; exit 2 ;; esac
    wanted "${e%%|*}" && printf '%s\n' "$e"
done > "$WORK/commands.final"

count() { wc -l < "$1" | tr -d ' '; }
log "[i] Plan: $(count "$WORK/dbs.final") database containers, $(count "$WORK/volumes.final") volumes, $(count "$WORK/paths.final") directories, $(count "$WORK/commands.final") app commands"
# An empty plan means something is wrong (no containers visible, or --only matched nothing).
# Counting it as a successful backup would let pruning delete the real snapshots over time.
if [ $(( $(count "$WORK/dbs.final") + $(count "$WORK/volumes.final") + $(count "$WORK/paths.final") + $(count "$WORK/commands.final") )) -eq 0 ]; then
    log "[✗] Nothing to back up${ONLY:+ (nothing matches --only $ONLY)}; no snapshot written"; exit 2
fi
if [ "$DRY_RUN" -eq 1 ]; then
    # Show each item with its size on disk (before compression), so a first run on a new
    # host does not accidentally include a large media library or file share.
    ensure_helper || { log "[✗] Could not build helper image"; exit 2; }
    size_of() { d run --rm --network none -v "$1:/src:ro" "$HELPER_IMAGE" du -sh /src 2>/dev/null | cut -f1; }
    while IFS='|' read -r c kind; do printf '  %-7s %8s  %s (%s)\n' dump "-" "$c" "$kind"; done < "$WORK/dbs.final"
    skips() { local w; w=$(within_for "$1" | tr '\n' ' ' | sed 's/ $//'); [ -z "$w" ] || printf '  (size includes skipped: %s)' "$w"; }
    while IFS= read -r v; do printf '  %-7s %8s  %s%s\n' volume "$(size_of "$v")" "$v" "$(skips "$v")"; done < "$WORK/volumes.final"
    while IFS= read -r p; do printf '  %-7s %8s  %s%s\n' path "$(size_of "$p")" "$p" "$(skips "$p")"; done < "$WORK/paths.final"
    while IFS='|' read -r name file cmd; do printf '  %-7s %8s  %s (%s)\n' command "-" "$name" "$cmd"; done < "$WORK/commands.final"
    log "[i] Destination: ${DEST:-<local only>}/$HOST/$STAMP (dry run, no backup written)"
    exit 0
fi

###
# Run
###

mkdir -p "$STAGING"
if ! mkdir "$LOCK" 2>/dev/null; then
    if [ -f "$LOCK/pid" ] && kill -0 "$(cat "$LOCK/pid")" 2>/dev/null; then
        HEARTBEAT=0 # the run in progress reports for itself
        log "[✗] Another backup is running (pid $(cat "$LOCK/pid"))"; exit 2
    fi
    log "[!] Removing stale lock"; rm -rf "$LOCK"; mkdir "$LOCK" || exit 2
fi
echo $$ > "$LOCK/pid"

ensure_helper || { log "[✗] Could not build helper image"; exit 2; }
mkdir -p "$OUT/db" "$OUT/volumes" "$OUT/paths" "$OUT/commands" "$OUT/meta"
printf 'status\tkind\tname\tfile\tbytes\n' > "$MANIFEST"
log "[i] Writing to $OUT"

while IFS='|' read -r c kind; do dump_db "$c" "$kind"; done < "$WORK/dbs.final"
while IFS= read -r v; do archive volume "$v" "volumes/$(safe_name "$v").tar.zst"; done < "$WORK/volumes.final"
while IFS= read -r p; do archive path "$p" "paths/$(safe_name "$p").tar.zst"; done < "$WORK/paths.final"
while IFS='|' read -r name file cmd; do run_command "$name" "$file" "$cmd"; done < "$WORK/commands.final"

# Reference material for restores. Note: inspect output includes container environment (secrets).
d ps -a --format '{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Label "com.docker.compose.project.working_dir"}}' > "$OUT/meta/containers.tsv"
# shellcheck disable=SC2046
d inspect $(d ps -aq) > "$OUT/meta/inspect.json" 2>/dev/null
d volume ls > "$OUT/meta/volumes.txt"
{ echo "host=$HOST"; echo "stamp=$STAMP"; echo "script_version=3"; d version --format 'docker={{.Server.Version}}'; } > "$OUT/meta/info.txt"

log "[i] Local snapshot: $(du -sh "$OUT" | cut -f1)"

###
# Upload and retention
###

prune() { # list-function delete-function: keeps KEEP_MIN newest, deletes the rest older than KEEP_DAYS
    local cutoff
    cutoff=$(date -d "-$KEEP_DAYS days" +%Y-%m-%d 2>/dev/null || date -v-"$KEEP_DAYS"d +%Y-%m-%d)
    $1 | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}$' | sort -r | tail -n +$((KEEP_MIN + 1)) |
    while IFS= read -r run; do
        if [ "${run%%_*}" \< "$cutoff" ]; then log "[i] Pruning $run"; $2 "$run"; fi
    done
}

list_remote() { rclone lsf --dirs-only ${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"} "$DEST/$HOST" | sed 's|/$||'; }
delete_remote() { rclone purge ${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"} "$DEST/$HOST/$1"; }
list_local() { ls -1 "$STAGING"; }
delete_local() { rm -rf "${STAGING:?}/$1"; }

UPLOADED=0
if [ -n "$DEST" ] && [ "$UPLOAD" -eq 1 ]; then
    # Upload under a temporary name and rename it when complete, so an interrupted upload
    # never looks like a finished snapshot (pruning and restores only see finished ones).
    # Leftovers from earlier interrupted uploads are removed first.
    rclone lsf --dirs-only ${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"} "$DEST/$HOST" 2>/dev/null | sed 's|/$||' |
        grep '^\.partial-' | while IFS= read -r old; do
            log "[i] Removing interrupted upload $old"
            rclone purge ${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"} "$DEST/$HOST/$old"
        done
    PARTIAL="$DEST/$HOST/.partial-$STAMP"
    if rclone copy ${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"} "$OUT" "$PARTIAL" &&
       rclone moveto ${RCLONE_FLAGS[@]+"${RCLONE_FLAGS[@]}"} "$PARTIAL" "$DEST/$HOST/$STAMP"; then
        UPLOADED=1; log "[✓] Copied to $DEST/$HOST/$STAMP"
    else
        FAILED=1; log "[✗] Copy to $DEST/$HOST/$STAMP failed; snapshot kept in $OUT"
    fi
fi

if [ "$FAILED" -eq 0 ]; then
    if [ "$UPLOADED" -eq 1 ]; then
        prune list_remote delete_remote
        # Locally keep only the newest KEEP_LOCAL runs.
        list_local | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}$' | sort -r | tail -n +$((KEEP_LOCAL + 1)) |
        while IFS= read -r run; do delete_local "$run"; done
    elif [ -z "$DEST" ]; then
        prune list_local delete_local
    fi
    log "[✓] Backup finished"
    FINISHED=1
    exit 0
fi

log "[✗] Backup finished with failures; nothing was pruned. See $MANIFEST"
exit 1
