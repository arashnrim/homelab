# Sure

Sure is a self-hosted personal finance application for tracking accounts, spending, cash flow, and net worth. It's a community fork of [Maybe](../maybe/README.md).

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service  | Image                                   | Port                           |
| :------- | :-------------------------------------- | :----------------------------- |
| `web`    | `ghcr.io/we-promise/sure`               | `PORT` (default `3000`) → 3000 |
| `worker` | `ghcr.io/we-promise/sure`               | —                              |
| `db`     | `postgres`                              | —                              |
| `redis`  | `redis`                                 | —                              |
| `backup` | `prodrigestivill/postgres-backup-local` | — (`backup` profile only)      |

## Configuration

- The environment variables are defined inline in `compose.yaml` with defaults, but set `SECRET_KEY_BASE` and the Postgres credentials yourself before running; the defaults are well known. `OPENAI_ACCESS_TOKEN` is optional.
  - See [Sure's Docker hosting documentation](https://github.com/we-promise/sure/blob/main/docs/hosting/docker.md) for more information on deployment and configuration.
- `.env.template`, to be copied to `.env`, holds further settings, but note that no service loads it with `env_file`; only `PORT` and the inline `${...}` values are read from it.

## Data and backups

- Uploads are kept in the `data` Docker volume, the database in `pg_data`, and Redis data in `redis_data`.
- The optional `backup` profile (`docker compose --profile backup up -d`) dumps Postgres daily to `/etc/sure/backups`, keeping 7 daily, 4 weekly, and 6 monthly dumps.
- Nothing here is backed up while the stack isn't deployed.

## Things to note

- The `web` and `worker` services use public DNS resolvers (`8.8.8.8` and `1.1.1.1`) instead of the host's.
