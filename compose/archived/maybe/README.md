# Maybe

Maybe is a self-hosted personal finance management application built with Rails. It provides comprehensive financial tracking, analysis, and planning tools for managing your wealth.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service  | Image                         | Port          |
| :------- | :---------------------------- | :------------ |
| `app`    | `ghcr.io/maybe-finance/maybe` | `9002` → 3000 |
| `worker` | `ghcr.io/maybe-finance/maybe` | —             |
| `db`     | `postgres`                    | —             |
| `redis`  | `redis`                       | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - Set `SECRET_KEY_BASE` to a random value. `compose.yaml` falls back to a well-known default from upstream's example if it's missing, which you shouldn't rely on.
  - The Postgres credentials also have defaults in `compose.yaml`; override them in `.env`.
  - OpenAI integration (`OPENAI_ACCESS_TOKEN`) is optional; if you enable it, set spending limits on your account to avoid unexpected charges.
  - See [Maybe's documentation](https://github.com/maybe-finance/maybe) for more information on supported environment variables and expected values.

## Data and backups

- The database is kept in the `pg_data` Docker volume, uploads in `storage`, and Redis data in `redis_data`. Nothing here is backed up while the stack isn't deployed.

## Things to note

- The `worker` service runs Sidekiq for background jobs, using Redis as its queue.
- Health checks are configured for both the database and Redis, and the app waits for both before starting.
- [Sure](../sure/README.md) is a community fork of Maybe, set up the same way.
