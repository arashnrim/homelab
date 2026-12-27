# Umami

Umami is a simple, fast, privacy-focused alternative to Google Analytics. It's a free and open-source web analytics solution that respects user privacy while providing you with the insights you need to understand your website traffic.

## Services

| Service | Image                          | Port          |
| :------ | :----------------------------- | :------------ |
| `app`   | `ghcr.io/umami-software/umami` | `9005` → 3000 |

## Configuration

- Copy `.env.template` to `.env`, then complete it before running.
  - `APP_SECRET` should be a random alphanumeric string. Umami uses it internally.
  - `POSTGRES_PASSWORD` has to match the password of Umami's account on the shared server. Use only letters, digits, `-`, and `_`, because it becomes part of the database URL.
  - See [Umami's documentation](https://umami.is/docs/environment-variables) for more information on supported environment variables and expected values.

## Data and backups

- Analytics data is stored in the `umami` database on the shared [Postgres 18](../postgres-18/README.md) server.
- `backup-homelab` dumps that database while the server runs. See [`scripts/`](../../scripts/README.md).

## Things to note

- Deploy [`postgres-18`](../postgres-18/README.md) first, and create Umami's account and database by following its steps for adding a service.
- The app doesn't wait for the database, so it may restart a few times when the shared server isn't ready. It has a health check on `/api/heartbeat`.
