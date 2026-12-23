#!/usr/bin/env bash
#
# restore-homelab: restore items from a snapshot made by backup-homelab.
# Install it on your PATH without the extension, e.g. ~/.local/bin/restore-homelab.
#
# Usage: restore-homelab <command> <snapshot> [name] [options]
#
# <snapshot> is a snapshot directory (the one holding manifest.tsv), either local or an
# rclone path, e.g. "backup-server:/srv/backups/myhost/2026-01-01_030000".
# Remote snapshots are downloaded to a temporary directory (only the files needed).
#
# Commands:
#   list    <snapshot>               Show what the snapshot contains.
#   verify  <snapshot>               Check every file in the snapshot is intact.
#   db      <snapshot> <container>   Load a database dump into a running database container.
#   volume  <snapshot> <volume>      Restore a Docker volume.
#   path    <snapshot> <directory>   Restore a directory (bind mount or extra path).
#   all     <snapshot>               Restore every path, then every volume, then every
#                                    database whose container is running.
#
# Items of kind "command" were written by an app's own backup command. `list` and `verify`
# cover them, but the app restores them: copy the file out of the snapshot's commands/
# directory and give it to the app's own import command.
#
# Options:
#   --as TARGET       Restore somewhere else: another container (db), volume name (volume)
#                     or directory (path). Handy for trial restores.
#   --force           Allow replacing existing data:
#                       db:     required (the dump replaces the databases it contains)
#                       volume: current contents are saved to a .tar.zst, then cleared
#                       path:   the current directory is renamed to <dir>.pre-restore-<time>
#   --allow-running   db only: do not refuse when other containers of the same stack are
#                     running (they hold connections that make the restore fail).
#
# Safety: nothing that holds data is replaced without --force, and a volume or directory
# that a running container uses is never restored into. Stop the stack first.
#
# Rebuilding a whole host, roughly:
#   1. restore-homelab path ... for configuration directories (compose files, .env), or `all` in steps
#   2. `docker compose create` each stack (creates its volumes without starting it)
#   3. restore-homelab volume ... --force for each volume
#   4. start only the database containers, then restore-homelab db ... --force
#   5. start everything
#
# Exit codes: 0 = done, 1 = something failed, 2 = refused or bad usage.

set -uo pipefail
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

HELPER_IMAGE="homelab-backup-helper:1"
HELPER_BASE="alpine:3"
SAVE_DIR="$HOME/.local/state/homelab-restore"
DOCKER="${DOCKER:-}"
if [ -z "$DOCKER" ]; then
    if [ "$(uname -s)" = Linux ] && [ "$(id -u)" -ne 0 ]; then DOCKER="sudo docker"; else DOCKER="docker"; fi
fi

log() { printf '%s %s\n' "$(date '+%F %T')" "$*"; }
die() { log "[✗] $*"; exit 2; }
d() { $DOCKER "$@"; }
usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; }

###
# Arguments
###

CMD=""; SNAP=""; NAME=""; AS=""; FORCE=0; ALLOW_RUNNING=0
while [ $# -gt 0 ]; do
    case "$1" in
        --as) AS="${2:?--as needs a target}"; shift ;;
        --force) FORCE=1 ;;
        --allow-running) ALLOW_RUNNING=1 ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "Unknown option: $1" >&2; exit 2 ;;
        *) if [ -z "$CMD" ]; then CMD="$1"; elif [ -z "$SNAP" ]; then SNAP="$1"; elif [ -z "$NAME" ]; then NAME="$1"
           else echo "Too many arguments" >&2; exit 2; fi ;;
    esac
    shift
done
[ -n "$CMD" ] && [ -n "$SNAP" ] || { usage >&2; exit 2; }
case "$CMD" in
    list|verify|all) [ -z "$NAME" ] || die "'$CMD' takes no name" ;;
    db|volume|path) [ -n "$NAME" ] || die "'$CMD' needs a name (see: $0 list <snapshot>)" ;;
    *) die "Unknown command: $CMD" ;;
esac
[ -z "$AS" ] || [ "$CMD" != all ] || die "--as cannot be used with 'all'"

STAMP=$(date +%Y-%m-%d_%H%M%S)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/homelab-restore.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

###
# Snapshot access
###

SNAP=${SNAP%/}
REMOTE=0
if [ -d "$SNAP" ]; then
    DIR="$SNAP"
elif case "$SNAP" in *:*) true ;; *) false ;; esac; then
    REMOTE=1; DIR="$WORK/snapshot"; mkdir -p "$DIR"
    rclone copyto "$SNAP/manifest.tsv" "$DIR/manifest.tsv" || die "Could not read $SNAP/manifest.tsv"
else
    die "No snapshot at $SNAP"
fi
[ -f "$DIR/manifest.tsv" ] || die "$SNAP has no manifest.tsv (not a backup-homelab snapshot?)"

fetch() { # relative file -> ensures it is in $DIR
    [ -f "$DIR/$1" ] && return 0
    [ "$REMOTE" -eq 1 ] || return 1
    log "[i] Downloading $1"
    rclone copyto "$SNAP/$1" "$DIR/$1"
}

entries() { # kind -> "name<TAB>file<TAB>status" lines
    awk -F'\t' -v k="$1" 'NR > 1 && $2 == k { print $3 "\t" $4 "\t" $1 }' "$DIR/manifest.tsv"
}

file_for() { # kind name -> file (fails if missing or not ok)
    local line
    local status
    line=$(entries "$1" | awk -F'\t' -v n="$2" '$1 == n' | head -n 1)
    [ -n "$line" ] || { log "[✗] No $1 named '$2' in this snapshot"; return 1; }
    status=$(printf '%s\n' "$line" | cut -f3)
    [ "$status" = ok ] || log "[!] The backup of $1 '$2' was recorded as failed: $status" >&2
    printf '%s\n' "$line" | cut -f2
}

if command -v zstd >/dev/null 2>&1; then
    unzst() { zstd -dc "$1"; }
    test_zst() { zstd -q -t "$1"; }
else
    unzst() { d run --rm -i "$HELPER_IMAGE" zstd -dc < "$1"; }
    test_zst() { d run --rm -i "$HELPER_IMAGE" zstd -q -t < "$1"; }
fi

intact() { # relative file -> 0 if the archive or dump decompresses cleanly
    case "$1" in
        *.zst) test_zst "$DIR/$1" ;;
        *.gz)  gzip -t "$DIR/$1" ;;
        *.zip) unzip -tqq "$DIR/$1" >/dev/null ;;
        *) true ;;
    esac
}

ensure_helper() {
    d image inspect "$HELPER_IMAGE" >/dev/null 2>&1 && return 0
    log "[i] Building helper image $HELPER_IMAGE from $HELPER_BASE"
    printf 'FROM %s\nRUN apk add --no-cache sqlite tar zstd\n' "$HELPER_BASE" | d build -q -t "$HELPER_IMAGE" - >/dev/null
}

###
# Commands
###

cmd_list() {
    if fetch meta/info.txt 2>/dev/null; then sed 's/^/  /' "$DIR/meta/info.txt"; echo; fi
    column -t -s "$(printf '\t')" "$DIR/manifest.tsv"
}

cmd_verify() {
    local bad=0 status kind name file rc
    while IFS="$(printf '\t')" read -r status kind name file _; do
        [ "$status" = status ] && continue
        if ! fetch "$file" 2>/dev/null; then log "[✗] $kind $name: $file missing"; bad=1; continue; fi
        intact "$file"
        rc=$?
        if [ $rc -ne 0 ]; then log "[✗] $kind $name: $file is corrupt"; bad=1
        elif [ "$status" != ok ]; then log "[!] $kind $name: file intact, but the backup recorded: $status"; bad=1
        else log "[✓] $kind $name"; fi
    done < "$DIR/manifest.tsv"
    return $bad
}

# --- databases ---------------------------------------------------------------

# shellcheck disable=SC2016
PG_LOAD='exec psql -X -q -o /dev/null -v ON_ERROR_STOP=0 -U "${POSTGRES_USER:-postgres}" -d postgres'

# shellcheck disable=SC2016
MYSQL_LOAD='
P="${MYSQL_ROOT_PASSWORD:-${MARIADB_ROOT_PASSWORD:-}}"
if [ -n "$P" ]; then U=root; else U="${MYSQL_USER:-${MARIADB_USER:-}}"; P="${MYSQL_PASSWORD:-${MARIADB_PASSWORD:-}}"; fi
CLI=$(command -v mariadb || command -v mysql) || { echo "no mysql client" >&2; exit 1; }
CNF=$(mktemp); chmod 600 "$CNF"
printf "[client]\nuser=%s\npassword=\"%s\"\n" "$U" "$(printf %s "$P" | sed '"'"'s/\\/\\\\/g; s/"/\\"/g'"'"')" > "$CNF"
"$CLI" --defaults-extra-file="$CNF"
RC=$?; rm -f "$CNF"; exit $RC'

# Two passes over the archive (copied into the container, as it is read twice): data and indexes
# first, then users and roles. Restoring users replaces the target's users with the snapshot's,
# which would end this restore's own login if it happened before the indexes were built.
# shellcheck disable=SC2016
MONGO_LOAD='
A=$(mktemp); cat > "$A"
set --
if [ -n "${MONGO_INITDB_ROOT_USERNAME:-}" ]; then
    CFG=$(mktemp); chmod 600 "$CFG"
    printf "password: '\''%s'\''\n" "$(printf %s "$MONGO_INITDB_ROOT_PASSWORD" | sed "s/'\''/'\'''\''/g")" > "$CFG"
    set -- --config="$CFG" -u "$MONGO_INITDB_ROOT_USERNAME" --authenticationDatabase admin
fi
mongorestore --quiet --archive="$A" --gzip --drop "$@" --nsExclude "admin.system.users" --nsExclude "admin.system.roles" &&
mongorestore --quiet --archive="$A" --gzip --drop "$@" --nsInclude "admin.system.users" --nsInclude "admin.system.roles"
RC=$?; rm -f "$A" "${CFG:-}"; exit $RC'

restore_db() { # name [target]
    local name="$1" target="${2:-$1}" file project others rc errors
    file=$(file_for db "$name") || return 1
    [ "$FORCE" -eq 1 ] || { log "[✗] Restoring a database replaces its data; re-run with --force"; return 2; }
    [ "$(d inspect -f '{{.State.Running}}' "$target" 2>/dev/null)" = true ] ||
        { log "[✗] Container '$target' is not running; start the database container first"; return 1; }

    # Other containers of the same stack keep connections open, which makes DROP DATABASE fail.
    project=$(d inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' "$target" 2>/dev/null)
    if [ -n "$project" ] && [ "$ALLOW_RUNNING" -eq 0 ]; then
        others=$(d ps --filter "label=com.docker.compose.project=$project" --format '{{.Names}}' | grep -vx "$target" | tr '\n' ' ')
        [ -z "$others" ] || { log "[✗] Stop the rest of the '$project' stack first ($others) or pass --allow-running"; return 2; }
    fi

    fetch "$file" || { log "[✗] Could not get $file"; return 1; }
    # Checked first: a dump that breaks off halfway could drop databases without recreating them.
    intact "$file" || { log "[✗] $file is corrupt or truncated; nothing changed"; return 1; }
    log "[i] Loading $file into $target"
    case "$file" in
        *.pg.sql.zst)       unzst "$DIR/$file" | d exec -i "$target" sh -c "$PG_LOAD" 2> "$WORK/err" ;;
        *.mysql.sql.zst)    unzst "$DIR/$file" | d exec -i "$target" sh -c "$MYSQL_LOAD" 2> "$WORK/err" ;;
        *.mongo.archive.gz) d exec -i "$target" sh -c "$MONGO_LOAD" < "$DIR/$file" 2> "$WORK/err" ;;
        *) log "[✗] Unknown dump type: $file"; return 1 ;;
    esac
    rc=$?
    errors=$(grep -c 'ERROR' "$WORK/err" || true)
    if [ -s "$WORK/err" ]; then
        log "[i] Messages from the restore ($errors errors; with Postgres, errors about the role you are"
        log "    connected as, or databases/roles that already exist, are expected):"
        head -n 20 "$WORK/err" | sed 's/^/    /'
    fi
    if [ $rc -ne 0 ]; then log "[✗] Restore into $target exited $rc"; return 1; fi
    log "[✓] Database $name restored into $target"
}

# --- volumes and directories -------------------------------------------------

users_of_volume() { d ps --filter "volume=$1" --format '{{.Names}}' | tr '\n' ' ' | sed 's/ $//'; }

users_of_path() { # running containers that bind-mount the path, a folder inside it, or a folder above it
    local id src
    for id in $(d ps -q); do
        d inspect -f '{{range .Mounts}}{{if eq .Type "bind"}}{{println .Source}}{{end}}{{end}}' "$id" |
        while IFS= read -r src; do
            [ -n "$src" ] || continue
            case "$src/" in "$1"/*) echo hit; break ;; esac      # same path, or inside it
            case "$1/" in "$src"/*) echo hit; break ;; esac      # path is inside the mount
        done | grep -q hit && d inspect -f '{{.Name}}' "$id" | sed 's|^/||'
    done | sort -u | tr '\n' ' ' | sed 's/ $//'
}

extract_into() { # file mount-spec
    unzst "$DIR/$1" | d run --rm -i --network none -v "$2:/dst" "$HELPER_IMAGE" tar -xf - -C /dst --numeric-owner --xattrs
}

restore_volume() { # name [target]
    local name="$1" target="${2:-$1}" file users saved
    file=$(file_for volume "$name") || return 1
    users=$(users_of_volume "$target")
    [ -z "$users" ] || { log "[✗] Volume '$target' is in use by running containers ($users); stop them first"; return 2; }
    fetch "$file" || { log "[✗] Could not get $file"; return 1; }
    intact "$file" || { log "[✗] $file is corrupt or truncated; nothing changed"; return 1; }

    if d volume inspect "$target" >/dev/null 2>&1; then
        if ! d run --rm -v "$target:/dst" "$HELPER_IMAGE" sh -c '[ -z "$(ls -A /dst)" ]'; then
            [ "$FORCE" -eq 1 ] || { log "[✗] Volume '$target' already has data; re-run with --force to replace it"; return 2; }
            mkdir -p "$SAVE_DIR"
            saved="$SAVE_DIR/volume-$target-$STAMP.tar.zst"
            log "[i] Saving current contents of '$target' to $saved"
            d run --rm -v "$target:/src:ro" "$HELPER_IMAGE" sh -c 'tar -C /src --numeric-owner --xattrs --sparse -cf - . | zstd -q -T0' > "$saved" ||
                { log "[✗] Could not save current contents; nothing changed"; return 1; }
            d run --rm -v "$target:/dst" "$HELPER_IMAGE" sh -c 'find /dst -mindepth 1 -maxdepth 1 -exec rm -rf {} +' || return 1
        fi
    else
        log "[i] Creating volume '$target' (tip: for Compose volumes, run 'docker compose create' first so the volume gets Compose's labels)"
        d volume create "$target" >/dev/null || return 1
    fi

    log "[i] Extracting $file into volume '$target'"
    extract_into "$file" "$target" || { log "[✗] Extraction into '$target' failed"; return 1; }
    log "[✓] Volume $name restored into '$target'"
}

restore_path() { # name [target]
    local name="$1" target="${2:-$1}" file users parent base
    file=$(file_for path "$name") || return 1
    target=${target%/}
    case "$target" in /*) ;; *) target="$(pwd)/$target" ;; esac
    users=$(users_of_path "$target")
    [ -z "$users" ] || { log "[✗] $target (or a folder in or above it) is mounted by running containers ($users); stop them first"; return 2; }
    fetch "$file" || { log "[✗] Could not get $file"; return 1; }
    intact "$file" || { log "[✗] $file is corrupt or truncated; nothing changed"; return 1; }

    parent=$(dirname "$target"); base=$(basename "$target")
    # Check and move through the helper container, so this works for root-owned paths without host sudo.
    if d run --rm -v "$parent:/p" "$HELPER_IMAGE" sh -c "[ -e \"/p/$base\" ] && [ -n \"\$(ls -A \"/p/$base\" 2>/dev/null)\" ]"; then
        [ "$FORCE" -eq 1 ] || { log "[✗] $target already has data; re-run with --force to replace it"; return 2; }
        log "[i] Moving current $target aside to $target.pre-restore-$STAMP"
        d run --rm -v "$parent:/p" "$HELPER_IMAGE" mv "/p/$base" "/p/$base.pre-restore-$STAMP" || return 1
    fi

    log "[i] Extracting $file into $target"
    extract_into "$file" "$target" || { log "[✗] Extraction into $target failed"; return 1; }
    log "[✓] Directory $name restored into $target"
}

cmd_all() {
    local failed=0 name rest
    log "[i] Restoring everything from $SNAP: directories, then volumes, then databases"
    while IFS="$(printf '\t')" read -r name rest; do restore_path "$name" || failed=1; done < <(entries path)
    while IFS="$(printf '\t')" read -r name rest; do restore_volume "$name" || failed=1; done < <(entries volume)
    while IFS="$(printf '\t')" read -r name rest; do
        if [ "$(d inspect -f '{{.State.Running}}' "$name" 2>/dev/null)" = true ]; then restore_db "$name" || failed=1
        else log "[!] Skipping database $name: container not running (start it, then: $0 db $SNAP $name --force)"; failed=1; fi
    done < <(entries db)
    while IFS="$(printf '\t')" read -r name rest; do
        log "[!] Not restored: $name, which its own app restores (${rest%%$'\t'*} in the snapshot)"
    done < <(entries command)
    return $failed
}

###
# Main
###

case "$CMD" in
    list) cmd_list; exit 0 ;;
    verify) ensure_helper; cmd_verify; exit $? ;;
esac

d info >/dev/null 2>&1 || die "Docker is not reachable with '$DOCKER'"
ensure_helper || die "Could not build helper image"

case "$CMD" in
    db)     restore_db "$NAME" "${AS:-$NAME}" ;;
    volume) restore_volume "$NAME" "${AS:-$NAME}" ;;
    path)   restore_path "$NAME" "${AS:-$NAME}" ;;
    all)    cmd_all ;;
esac
exit $?
