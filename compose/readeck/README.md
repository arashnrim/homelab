# Readeck

Readeck is a self-hosted read-it-later service that allows you to save and manage articles and web content for offline reading. It provides a clean reading experience without distractions.

## Services

| Service | Image                          | Port          |
| :------ | :----------------------------- | :------------ |
| `app`   | `codeberg.org/readeck/readeck` | `9011` → 8000 |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - The `POSTGRES_*` values have to match the database and account created on the shared server. `compose.yaml` builds `READECK_DATABASE_SOURCE` from them.
  - See [Readeck's documentation](https://readeck.org/en/docs/) for more information on supported environment variables and expected values.

## Data and backups

- Saved articles are kept in the `data` Docker volume, and everything else in the `readeck` database on the shared [Postgres 18](../postgres-18/README.md) server.
- `backup-homelab` dumps that database while the server runs, and archives the `data` volume. See [`scripts/`](../../scripts/README.md).

## Things to note

- Deploy [`postgres-18`](../postgres-18/README.md) first, and create Readeck's account and database by following its steps for adding a service.
- The app doesn't wait for the database, so it may restart a few times when the shared server isn't ready.
