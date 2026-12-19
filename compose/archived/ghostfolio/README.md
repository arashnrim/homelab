# Ghostfolio

Ghostfolio is a self-hosted wealth management solution that helps you track, manage, and analyse your investment portfolio. It provides powerful insights into your assets and financial performance.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                   | Port          |
| :------ | :---------------------- | :------------ |
| `app`   | `ghostfolio/ghostfolio` | `9004` → 3333 |
| `db`    | `postgres`              | —             |
| `redis` | `redis`                 | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `ACCESS_TOKEN_SALT`, `JWT_SECRET_KEY`, `POSTGRES_PASSWORD`, and `REDIS_PASSWORD` should all be random values, and `DATABASE_URL` has to match the Postgres credentials.
  - See [Ghostfolio's documentation](https://github.com/ghostfolio/ghostfolio#self-hosting) for more information on supported environment variables and expected values.

## Data and backups

- The database is kept in the `pg_data` Docker volume; Redis is only a cache. Nothing here is backed up while the stack isn't deployed.

## Things to note

- Health checks are configured for all services, and the app waits for the database and Redis to be healthy before starting.
- Every container drops all capabilities (adding back only what Postgres needs) and runs with `no-new-privileges`.
- Redis requires `REDIS_PASSWORD` and refuses to start without it.
