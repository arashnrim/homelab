# Scripts

Backups for the Docker hosts in this home lab, and a watchdog for OrbStack.

| File                          | Purpose                                                                                                                                                                          |
| :---------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `backup-homelab.sh`           | Backs up one host: consistent database dumps, every other volume and bind mount, and chosen extra directories. Copies the snapshot to an rclone destination and prunes old ones. |
| `restore-homelab.sh`          | Lists, verifies, and restores items from those snapshots: databases, volumes, directories, or a whole host.                                                                      |
| `backup-homelab.conf.example` | Example per-host config for `backup-homelab`.                                                                                                                                    |
| `backup-sync.sh`              | Mirrors one large directory off the host, keeping replaced files. See [Large directories](#large-directories).                                                                   |
| `systemd/`                    | Timer and service to run `backup-homelab` on a schedule (Linux).                                                                                                                 |
| `launchd/`                    | The same for macOS.                                                                                                                                                              |
| `paperless/`                  | `backup-paperless`: a Paperless-ngx document export, synced off the host with dated versions. Config example and launchd job alongside.                                          |
| `orbstack-watchdog.sh`        | Starts OrbStack again when its engine stops, e.g. after a crash at login (macOS). See [OrbStack watchdog](#orbstack-watchdog).                                                   |

## How a backup works

- **Databases** (Postgres, MariaDB/MySQL, MongoDB) are dumped while they run, inside their own container, using that container's credentials. Their data directories are not copied.
  - Postgres gets one file per database, plus one for the server's accounts, so one database can be restored without touching the others. MariaDB/MySQL and MongoDB get one file per container.
- **Everything else mounted into a container** (volumes and bind mounts) is archived with `tar` and `zstd`. SQLite files inside are copied with SQLite's online backup, so the archive is consistent. Caches (Redis/Valkey) are skipped.
- **Apps outside Docker** that have their own backup command (`COMMANDS` in the config) are backed up by running it. The file it writes is checked and stored in the snapshot's `commands/` directory.
- Each run writes one snapshot: `<destination>/<hostname>/<YYYY-MM-DD_HHMMSS>/`, with a `manifest.tsv` listing every item and whether it succeeded.
- Snapshots older than `KEEP_DAYS` are pruned, but only after a run where everything succeeded.

`backup-homelab` takes a few options:

| Option           | Does                                                         |
| :--------------- | :----------------------------------------------------------- |
| `--dry-run`      | Lists every item it would back up, with its size, and stops. |
| `--no-upload`    | Writes the snapshot locally without copying it to `DEST`.    |
| `--only PATTERN` | Backs up only the items matching `PATTERN`.                  |
| `--config FILE`  | Reads `FILE` instead of the default config.                  |

It exits with `0` when everything succeeded, `1` when some items failed (see `manifest.tsv`), and `2` when it couldn't run at all. Run `backup-homelab --help` and `restore-homelab --help` for all options.

## When everything runs

| When                                 | Job                                                                    |
| :----------------------------------- | :--------------------------------------------------------------------- |
| Tuesday and Saturday, 22:30          | Snapshots of every host, and the [Paperless export](#paperless-export) |
| When the Immich host's snapshot ends | The Immich library ([`backup-sync`](#large-directories))               |
| Wednesday and Sunday, 00:00          | The file share ([`backup-sync`](#large-directories))                   |

The order matters in two places:

- **The share comes last**, because the Paperless export lands on it.
- **The photos come after the database dump**, so a restore never lists a photo that isn't in the backup. If the snapshot fails, the photos are still copied.

The Paperless export can run alongside its host's snapshot. Both only read Paperless's data, and the export directory is excluded from the snapshot.

## Install on a host

In this home lab, [Ansible](../ansible/README.md) does all of this for `backup-homelab` and `restore-homelab`: it installs the scripts, writes each host's config, and sets up the schedule. The steps below are what it does, for a host it doesn't manage.

The installed copies in `~/.local/bin` don't follow the repo on their own, so reinstall them (or re-run the playbook) whenever a script changes.

Needs bash, Docker, and rclone if snapshots go anywhere off the host.

```sh
install -m 755 backup-homelab.sh ~/.local/bin/backup-homelab
install -m 755 restore-homelab.sh ~/.local/bin/restore-homelab
mkdir -p ~/.config/backup-homelab
cp backup-homelab.conf.example ~/.config/backup-homelab/config   # then edit it
backup-homelab --dry-run                                         # lists every item with its size
```

Check the dry run before the first real backup: without excludes, a large media library or file share mounted into a container will be included.

Both schedules below run every Tuesday and Saturday at 22:30, in the host's local time.

### Schedule it (Linux)

The units are templates: the part after `@` is the user to run as. To run a host on another time zone's clock, override `OnCalendar` with a drop-in, as described at the top of the timer file.

```sh
sudo cp systemd/backup-homelab@.service systemd/backup-homelab@.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl start backup-homelab@$USER.service          # one run now, to test
journalctl -u backup-homelab@$USER                          # its log
sudo systemctl enable --now backup-homelab@$USER.timer     # then schedule it
systemctl list-timers 'backup-homelab@*'
```

### Schedule it (macOS)

launchd does not keep the script's output, so set `LOG_FILE` in the config first, e.g. `LOG_FILE="$HOME/Library/Logs/backup-homelab/backup-homelab.log"`.

```sh
cp launchd/local.backup-homelab.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/local.backup-homelab.plist
launchctl kickstart gui/$(id -u)/local.backup-homelab      # one run now, to test
tail ~/Library/Logs/backup-homelab/backup-homelab.log
```

### Get alerted when a backup fails

After every full run, `backup-homelab` can ping a heartbeat monitor with its exit code. The monitor alerts you when a run fails, and when no ping arrives in time (e.g. the host was off or the schedule broke). In this home lab that's [Checkmate](../compose/checkmate/README.md):

1. In Checkmate, generate a ping key under **Settings → Monitoring** if there isn't one yet.
2. Add a heartbeat monitor per host with its own slug, e.g. `backup-thinkcentre`, and a notification channel. Runs are at most four days apart, so use an alert window of a little over four days.
3. On each host, save that monitor's ping URL. It holds the ping key, so it stays out of this repo and Ansible doesn't manage it:

   ```sh
   (umask 077; cat > ~/.config/backup-homelab/heartbeat-url)   # paste the URL, then press Enter and Ctrl-D
   # https://<checkmate-host>/api/v1/heartbeat/<pingKey>/backup-thinkcentre
   ```

Without that file, backups still run, and each full run logs that nobody is alerted. Runs with `--only`, `--no-upload`, or `--dry-run` never ping, so they can't hide a missed backup. Checkmate runs on the VPS, so it can't alert you while the VPS itself is down.

## Paperless export

`backup-homelab` captures Paperless's database and volumes, which a full restore needs. `paperless/backup-paperless.sh` adds Paperless's own `document_exporter` output: plain files plus a manifest that can be read without Paperless and imported into any later version with `document_importer`. It syncs the export to `$DEST/Latest` and moves anything a run replaces or deletes to `$DEST/<YYYY-MM-DD>`.

```sh
install -m 755 paperless/backup-paperless.sh ~/.local/bin/backup-paperless
mkdir -p ~/.config/backup-paperless
cp paperless/backup-paperless.conf.example ~/.config/backup-paperless/config   # set DEST and CONTAINER
backup-paperless --dry-run
```

For the stack in [`compose/paperless`](../compose/paperless/README.md), `CONTAINER` is `paperless-app`. Schedule it with `paperless/local.backup-paperless.plist` on macOS (installed like the one above; it runs every Tuesday and Saturday at 22:30), or with a systemd timer on Linux.

Ansible doesn't manage `backup-paperless`, so reinstall it by hand whenever the script or the launchd job changes.

It can alert you like `backup-homelab` does: give it [a heartbeat monitor](#get-alerted-when-a-backup-fails) of its own, and save the ping URL in `~/.config/backup-paperless/heartbeat-url`.

## Large directories

A photo library or a file share is too big to go into every snapshot, so `backup-sync` mirrors it instead. Each directory is a job. It syncs to `<destination>/Latest`, and moves anything a run replaces or deletes to `<destination>/<YYYY-MM-DD>`. Nothing prunes those dated directories.

[Ansible](../ansible/README.md) sets the jobs up from `backup_sync_jobs` in a host's `host_vars`. A job either has its own `schedule`, or sets `after_snapshot` to run when that host's `backup-homelab` ends.

```sh
backup-sync --dry-run <job>                        # what would change
sudo systemctl start backup-sync@<job>.service     # run it now
journalctl -u backup-sync@<job>                    # its log
```

A job refuses to run when its directory is missing or empty, so a missing mount can't empty the mirror. For alerts, give each job [a heartbeat monitor](#get-alerted-when-a-backup-fails) of its own, and save the ping URL in `~/.config/backup-sync/<job>/heartbeat-url`.

## Restore

```sh
restore-homelab list   <snapshot>                       # what is in it
restore-homelab verify <snapshot>                       # are all files intact
restore-homelab volume <snapshot> <volume> --as test_vol  # trial restore somewhere else
restore-homelab db     <snapshot> <container>/<database> --as test-db --force  # trial restore into another container
restore-homelab db     <snapshot> <container>/<database> --force  # replace one Postgres database
restore-homelab db     <snapshot> <container> --force             # replace everything dumped from a container
```

`<snapshot>` is a local directory or an rclone path to one snapshot. Nothing holding data is replaced without `--force`, and nothing a running container uses is touched. For Postgres, a restore also refuses while any app is connected to what it would replace, whichever stack that app is in.

Restoring one Postgres database adds the accounts the server lacks and leaves existing ones as they are. Restoring a whole container also resets its accounts, passwords included, to the snapshot's. Snapshots from before databases had their own files still restore, but only a whole container at a time.

`restore-homelab --help` describes rebuilding a whole host.

### Immich

Immich comes back in two parts: its database from a snapshot, and its photos from the `backup-sync` mirror. `restore-homelab` only handles the first. Both need rclone set up with the same remote, including its encryption password, so keep that somewhere outside the home lab.

These steps rebuild Immich on an empty host, from its Compose directory with `.env` filled in. Don't start the whole stack yet: the database has to be restored before the app first runs.

1. Copy the photos into `UPLOAD_LOCATION`. `<mirror>` is the job's `dest`.

   ```sh
   rclone copy <mirror>/Latest <UPLOAD_LOCATION> --progress
   ```

2. Start only the database, and load the dump once the container is healthy. Use the newest snapshot, which `Latest` was copied right after. `immich` is the default `DB_DATABASE_NAME`.

   ```sh
   docker compose up -d db
   restore-homelab db <snapshot> immich-db/immich --force
   ```

3. Start the rest, then check that a few recent photos open at full size.

   ```sh
   docker compose up -d
   ```

Use the Immich and database image versions the snapshot was taken with, and upgrade afterwards. They're listed in the snapshot's `meta/containers.tsv`.

If Immich already runs on the host, run `docker compose stop` first. Step 2 then replaces its current database.

Photos that were deleted or replaced before the last sync are in the mirror's dated directories, not in `Latest`. An external library isn't part of the mirror, so restore it from wherever it's backed up.

### Hermes

On the Mac, each snapshot includes `commands/hermes.zip`, written by `hermes backup`. It holds Hermes's config, sessions, skills, memories and scheduled jobs, **along with its API keys and sign-in tokens in plain text**, so keep any copy you take out of a snapshot private and delete it afterwards. Hermes's Honcho memory is in the `honcho-db` dump instead.

```sh
rclone copy backup:Snapshots/ars-mac-mini/<timestamp>/commands/hermes.zip .
hermes import hermes.zip   # overwrites the current Hermes data, after asking
```

On a fresh Hermes install, the first import can end with "Import incomplete" because the Honcho plugin was only just restored. Run the same command again to finish it.

## OrbStack watchdog

OrbStack doesn't start its engine again after a crash, which takes every container on the Mac down. `orbstack-watchdog` checks once a minute, and starts the engine once two checks in a row find it stopped. After each start it waits 2, 4, 8, 16, then 30 minutes before the next one, and goes back to 2 once the engine has stayed up for that long.

Install it with Ansible, from `ansible/`. Running it again also loads the launchd agent if it went missing.

```sh
ansible-playbook site.yml -t orbstack
```

> [!IMPORTANT]
> It can't tell a crash from you quitting OrbStack, so pause it first when you want OrbStack to stay off.

```sh
touch ~/.config/orbstack-watchdog/paused     # pause
rm ~/.config/orbstack-watchdog/paused        # resume
tail ~/Library/Logs/orbstack-watchdog.log    # what it did
```

What it doesn't cover:

- **The login screen.** It's a launchd agent, so it runs only while you're logged in, and so does OrbStack. After a restart that stops at the login screen, both wait for you.
- **An engine that's running but stuck.** It only looks at whether the engine is running, not at whether Docker responds or the containers and their apps work. It never stops or restarts a running engine.
- **Telling you.** It only writes to its log. Monitor the services themselves to hear about an outage.

`tests/orbstack-watchdog.sh` tests it with a fake `orbctl` and clock, so it's safe to run while OrbStack is in use.
