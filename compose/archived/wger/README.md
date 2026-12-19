# wger

wger is a self-hosted workout and exercise management platform. It provides tools for creating and tracking workouts, managing exercises, and monitoring your fitness progress.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service         | Image         | Port        |
| :-------------- | :------------ | :---------- |
| `app`           | `wger/server` | —           |
| `nginx`         | `nginx`       | `9012` → 80 |
| `db`            | `postgres`    | —           |
| `cache`         | `redis`       | —           |
| `celery_worker` | `wger/server` | —           |
| `celery_beat`   | `wger/server` | —           |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - Set `SECRET_KEY` and `SIGNING_KEY` to random values, and `SITE_URL` to the URL you reach wger at.
  - See [wger's documentation](https://wger.readthedocs.io/) for more information on supported environment variables and expected values.
- Nginx and Redis read their configs from `/etc/wger/nginx/nginx.conf` and `/etc/wger/redis/redis.conf` on the host.
- The database credentials are set inline in `compose.yaml`.

## Data and backups

- Static files and media uploads are kept in the `static` and `media` Docker volumes, the database in `pg_data`, Redis data in `redis_data`, and Celery Beat's schedule in `celery_beat`. Nothing here is backed up while the stack isn't deployed.

## Things to note

- Nginx serves the static and media files and proxies everything else to the app.
- Celery runs background jobs, such as syncing exercises and ingredients from wger's servers; `celery_beat` schedules them.
- Health checks are configured for every service except `celery_beat`, and services wait for their dependencies to be healthy before starting.
- The app's health check allows up to five minutes for the first start, while it runs migrations.
