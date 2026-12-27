# Wakapi

Wakapi is a self-hosted WakaTime alternative that tracks your coding activity and provides insights into your development habits. It helps you monitor productivity and analyse your coding patterns.

## Services

| Service | Image                  | Port          |
| :------ | :--------------------- | :------------ |
| `app`   | `ghcr.io/muety/wakapi` | `9008` → 3000 |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `WAKAPI_DB_NAME`, `WAKAPI_DB_USER`, and `WAKAPI_DB_PASSWORD` have to match the database and account created on the shared server. The host is set in `compose.yaml`.
  - Set `WAKAPI_PASSWORD_SALT` to a random value, and `WAKAPI_PUBLIC_URL` to the URL you reach Wakapi at.
  - `WAKAPI_ALLOW_SIGNUP` controls whether new users can register.
  - See [Wakapi's documentation](https://github.com/muety/wakapi) for more information on supported environment variables and expected values.

## Data and backups

- Coding activity and user statistics are stored in the `wakapi` database on the shared [Postgres 18](../postgres-18/README.md) server.
- `backup-homelab` dumps that database while the server runs, and can restore it without touching the other services' data. See [`scripts/`](../../scripts/README.md).

## Things to note

- Deploy [`postgres-18`](../postgres-18/README.md) first, and create Wakapi's account and database by following its steps for adding a service.
- The app doesn't wait for the database, so it may restart a few times when the shared server isn't ready.
