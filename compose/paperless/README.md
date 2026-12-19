# Paperless-ngx

Paperless-ngx is a community-supported open-source document management system that transforms your physical documents into a searchable online archive so you can keep less paper.

## Services

| Service  | Image                                 | Port          |
| :------- | :------------------------------------ | :------------ |
| `app`    | `ghcr.io/paperless-ngx/paperless-ngx` | `9003` → 8000 |
| `db`     | `postgres`                            | —             |
| `broker` | `valkey/valkey`                       | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `PAPERLESS_CONSUME_DIR` and `PAPERLESS_EXPORT_DIR` are host directories, mounted as the consume and export directories.
  - Set `PAPERLESS_SECRET_KEY` to a long random value and `PAPERLESS_URL` to the URL you reach Paperless-ngx at.
  - See [Paperless-ngx's documentation](https://docs.paperless-ngx.com/configuration/) for more information on supported environment variables and expected values.
- The database credentials are set inline in `compose.yaml`. Postgres isn't published outside the Compose network, so they never leave it.

## Data and backups

- Documents and thumbnails are kept in the `media` volume, the search index and other app data in `data`, and the database in `pg_data`.
- `backup-homelab` dumps the Postgres database while it runs, archives `data` and `media`, and skips the Valkey broker. The export directory can be excluded there, since it duplicates the media volume.
- On top of that, [`backup-paperless`](../../scripts/README.md#paperless-export) runs Paperless-ngx's own `document_exporter` into the export directory and syncs it off the host with dated versions. That export can be read without Paperless-ngx and imported into any later version.

## Things to note

- It's likely that Docker's VM layer on macOS stops Paperless-ngx's consumer from noticing new files in the consume directory. That's why `PAPERLESS_CONSUMER_POLLING` is set to a non-zero value, which makes Paperless-ngx check every set interval instead of relying on the filesystem watcher.
  - See [the documentation for `PAPERLESS_CONSUMER_POLLING`](https://docs.paperless-ngx.com/configuration/#PAPERLESS_CONSUMER_POLLING) for more information.
- Postgres 18 keeps its data in a versioned subdirectory, so `pg_data` is mounted at `/var/lib/postgresql` rather than `/var/lib/postgresql/data`.
