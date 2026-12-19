# Readeck

Readeck is a self-hosted read-it-later service that allows you to save and manage articles and web content for offline reading. It provides a clean reading experience without distractions.

## Services

| Service | Image                          | Port          |
| :------ | :----------------------------- | :------------ |
| `app`   | `codeberg.org/readeck/readeck` | `9011` → 8000 |
| `db`    | `postgres`                     | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `READECK_DATABASE_SOURCE` has to match the `POSTGRES_*` credentials, since both services read the same file.
  - See [Readeck's documentation](https://readeck.org/en/docs/) for more information on supported environment variables and expected values.

## Data and backups

- Saved articles are kept in the `data` Docker volume and the database in `pg_data`.
- `backup-homelab` dumps the Postgres database while it runs and archives the `data` volume. See [`scripts/`](../../scripts/README.md).

## Things to note

- Health checks are configured for both the app and the database, and the app waits for the database to be healthy before starting (and restarts if the database does).
