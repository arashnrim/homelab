# Wakapi

Wakapi is a self-hosted WakaTime alternative that tracks your coding activity and provides insights into your development habits. It helps you monitor productivity and analyse your coding patterns.

## Services

| Service | Image                  | Port          |
| :------ | :--------------------- | :------------ |
| `app`   | `ghcr.io/muety/wakapi` | `9008` → 3000 |
| `db`    | `postgres`             | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - The `WAKAPI_DB_*` values have to match the `POSTGRES_*` ones, since both services read the same file.
  - Set `WAKAPI_PASSWORD_SALT` to a random value, and `WAKAPI_PUBLIC_URL` to the URL you reach Wakapi at.
  - `WAKAPI_ALLOW_SIGNUP` controls whether new users can register.
  - See [Wakapi's documentation](https://github.com/muety/wakapi) for more information on supported environment variables and expected values.

## Data and backups

- Coding activity and user statistics are stored in Postgres, in the `pg_data` Docker volume.
- `backup-homelab` dumps the Postgres database while it runs. See [`scripts/`](../../scripts/README.md).

## Things to note

- The app doesn't wait for the database, so it may restart a few times on first boot while Postgres initialises.
