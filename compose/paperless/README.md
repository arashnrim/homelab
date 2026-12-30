# Paperless-ngx

Paperless-ngx is a community-supported open-source document management system that transforms your physical documents into a searchable online archive so you can keep less paper.

## Services

| Service  | Image                                 | Port          |
| :------- | :------------------------------------ | :------------ |
| `app`    | `ghcr.io/paperless-ngx/paperless-ngx` | `9003` → 8000 |
| `broker` | `valkey/valkey`                       | —             |

## Configuration

- Copy `.env.template` to `.env`, then complete it (or remove any irrelevant fields) before running.
  - `PAPERLESS_CONSUME_DIR` and `PAPERLESS_EXPORT_DIR` are host directories, mounted as the consume and export directories.
  - Set `PAPERLESS_SECRET_KEY` to a long random value and `PAPERLESS_URL` to the URL you reach Paperless-ngx at.
  - `PAPERLESS_DBPASS` has to match the password of Paperless-ngx's account on the shared server.
  - See [Paperless-ngx's documentation](https://docs.paperless-ngx.com/configuration/) for more information on supported environment variables and expected values.

## Data and backups

- Documents and thumbnails are kept in the `media` volume, and the search index and other app data in `data`. The database is on the shared [Postgres 18](../postgres-18/README.md) server.
- `backup-homelab` dumps the database while the server runs, archives `data` and `media`, and skips the Valkey broker. The export directory can be excluded there, since it duplicates the media volume.
- On top of that, a [`backup-sync`](../../scripts/README.md#paperless-export) job runs Paperless-ngx's own `document_exporter` into the export directory and syncs it off the host with dated versions. That export can be read without Paperless-ngx, or imported into the same version that made it.

## Things to note

- It's likely that Docker's VM layer on macOS stops Paperless-ngx's consumer from noticing new files in the consume directory. That's why `PAPERLESS_CONSUMER_POLLING` is set to a non-zero value, which makes Paperless-ngx check every set interval instead of relying on the filesystem watcher.
  - See [the documentation for `PAPERLESS_CONSUMER_POLLING`](https://docs.paperless-ngx.com/configuration/#PAPERLESS_CONSUMER_POLLING) for more information.
- Deploy [`postgres-18`](../postgres-18/README.md) first, and create Paperless-ngx's account and database by following its steps for adding a service.
