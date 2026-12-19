# Firefly III

Firefly III is a self-hosted personal finance manager for tracking expenses, income, budgets, and more.

## Services

| Service | Image             | Port          |
| :------ | :---------------- | :------------ |
| `app`   | `fireflyiii/core` | `9010` → 8080 |
| `db`    | `mariadb`         | —             |
| `cron`  | `alpine`          | —             |

## Configuration

- The environment variable file (`.env`) is a template; fill in the required values before running. Don't run with the blank template credentials!
  - Set a random `APP_KEY` of exactly 32 characters and a `STATIC_CRON_TOKEN` of exactly 32 characters.
  - Set `DB_PASSWORD` and `MYSQL_PASSWORD` to the same value.
  - Set `SITE_OWNER`, `APP_URL`, and `TZ` for the intended deployment.
- MariaDB receives only its four explicitly mapped `MYSQL_*` variables from `.env`, not the full Firefly III application environment.
- See the [Firefly III Docker installation guide](https://docs.firefly-iii.org/how-to/firefly-iii/installation/docker/) for the full list of supported environment variables.

## Data and backups

- Uploaded files and MariaDB data are kept in the named `upload` and `db` Docker volumes. The volume keys are carried over from the archived stack to keep its existing volume names.
- `backup-homelab` dumps the MariaDB database while it runs and archives the `upload` volume. See [`scripts/`](../../scripts/README.md).

## Things to note

- This stack follows the [official Firefly III Docker Compose example](https://raw.githubusercontent.com/firefly-iii/docker/main/docker-compose.yml)'s three-service layout: the app, MariaDB, and the scheduled cron caller. The Data Importer is a separate optional installation and isn't included here.
- The `cron` service calls Firefly III's cron endpoint at 03:00 every day using `STATIC_CRON_TOKEN`, in the time zone set by `TZ`.
- MariaDB is pinned to an LTS release rather than the floating `lts` tag, so major upgrades arrive as Renovate PRs to review.
- Docker publishes port `9010` on all of the host's interfaces by default. Firefly III has its own user authentication, but this stack doesn't add a reverse proxy or TLS; keep access private or put it behind a properly configured HTTPS proxy before exposing it beyond a trusted network.
- The archived Karakeep stack also uses port `9010`, so reactivating both would conflict.
