# Umami

Umami is a simple, fast, privacy-focused alternative to Google Analytics. It's a free and open-source web analytics solution that respects user privacy while providing you with the insights you need to understand your website traffic.

## Services

| Service | Image                          | Port          |
| :------ | :----------------------------- | :------------ |
| `app`   | `ghcr.io/umami-software/umami` | `9005` → 3000 |
| `db`    | `postgres`                     | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it before running.
  - `APP_SECRET` should be a random alphanumeric string. Umami uses it internally.
  - See [Umami's documentation](https://umami.is/docs/environment-variables) for more information on supported environment variables and expected values.
- The database credentials are set inline in `compose.yaml`. Postgres isn't published outside the Compose network, so they never leave it.

## Data and backups

- Analytics data is stored in Postgres, in the `pg_data` Docker volume.
- `backup-homelab` dumps the Postgres database while it runs. See [`scripts/`](../../scripts/README.md).

## Things to note

- The app waits for the database's health check before starting, and has a health check of its own on `/api/heartbeat`.
