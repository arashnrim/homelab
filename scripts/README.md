# Scripts

Backups for the Docker hosts in this home lab.

| File                          | Purpose                                                                                                                                                                          |
| :---------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `backup-homelab.sh`           | Backs up one host: consistent database dumps, every other volume and bind mount, and chosen extra directories. Copies the snapshot to an rclone destination and prunes old ones. |
| `restore-homelab.sh`          | Lists, verifies, and restores items from those snapshots: databases, volumes, directories, or a whole host.                                                                      |
| `homelab-backup.conf.example` | Example per-host config for `backup-homelab`.                                                                                                                                    |
| `systemd/`                    | Timer and service to run `backup-homelab` on a schedule (Linux).                                                                                                                 |
| `launchd/`                    | The same for macOS.                                                                                                                                                              |
| `paperless/`                  | `backup-paperless`: a Paperless-ngx document export, synced off the host with dated versions. Config example and launchd job alongside.                                          |

## How a backup works

- **Databases** (Postgres, MariaDB/MySQL, MongoDB) are dumped while they run, inside their own container, using that container's credentials. Their data directories are not copied.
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

## Install on a host

In this home lab, [Ansible](../ansible/README.md) does all of this for `backup-homelab` and `restore-homelab`: it installs the scripts, writes each host's config, and sets up the schedule. The steps below are what it does, for a host it doesn't manage.

The installed copies in `~/.local/bin` don't follow the repo on their own, so reinstall them (or re-run the playbook) whenever a script changes.

Needs bash, Docker, and rclone if snapshots go anywhere off the host.

```sh
install -m 755 backup-homelab.sh ~/.local/bin/backup-homelab
install -m 755 restore-homelab.sh ~/.local/bin/restore-homelab
mkdir -p ~/.config/homelab-backup
cp homelab-backup.conf.example ~/.config/homelab-backup/config   # then edit it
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

## Paperless export

`backup-homelab` captures Paperless's database and volumes, which a full restore needs. `paperless/backup-paperless.sh` adds Paperless's own `document_exporter` output: plain files plus a manifest that can be read without Paperless and imported into any later version with `document_importer`. It syncs the export to `$DEST/Latest` and moves anything a run replaces or deletes to `$DEST/<YYYY-MM-DD>`.

```sh
install -m 755 paperless/backup-paperless.sh ~/.local/bin/backup-paperless
mkdir -p ~/.config/backup-paperless
cp paperless/backup-paperless.conf.example ~/.config/backup-paperless/config   # set DEST and CONTAINER
backup-paperless --dry-run
```

For the stack in [`compose/paperless`](../compose/paperless/README.md), `CONTAINER` is `paperless-app`. Schedule it with `paperless/local.backup-paperless.plist` on macOS (installed like the one above; it runs every Tuesday and Saturday at 23:55), or with a systemd timer on Linux.

Ansible doesn't manage `backup-paperless`, so reinstall it by hand whenever the script changes.

## Restore

```sh
restore-homelab list   <snapshot>                       # what is in it
restore-homelab verify <snapshot>                       # are all files intact
restore-homelab volume <snapshot> <volume> --as test_vol  # trial restore somewhere else
```

`<snapshot>` is a local directory or an rclone path to one snapshot. Nothing holding data is replaced without `--force`, and nothing a running container uses is touched. `restore-homelab --help` describes rebuilding a whole host.

### Hermes

On the Mac, each snapshot includes `commands/hermes.zip`, written by `hermes backup`. It holds Hermes's config, sessions, skills, memories and scheduled jobs, **along with its API keys and sign-in tokens in plain text**, so keep any copy you take out of a snapshot private and delete it afterwards. Hermes's Honcho memory is in the `honcho-db` dump instead.

```sh
rclone copy backup:Snapshots/ars-mac-mini/<timestamp>/commands/hermes.zip .
hermes import hermes.zip   # overwrites the current Hermes data, after asking
```

On a fresh Hermes install, the first import can end with "Import incomplete" because the Honcho plugin was only just restored. Run the same command again to finish it.
