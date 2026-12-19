# Checkmate

Checkmate is a self-hosted website monitoring and uptime tracking solution. It provides real-time monitoring of your services with comprehensive status reporting and alerting capabilities.

## Services

| Service | Image                             | Port                     |
| :------ | :-------------------------------- | :----------------------- |
| `app`   | `ghcr.io/bluewave-labs/checkmate` | `127.0.0.1:9009` → 52345 |
| `db`    | `mongo`                           | —                        |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - See [Checkmate's documentation](https://github.com/bluewave-labs/checkmate) for more information on supported environment variables and expected values.
- `DB_CONNECTION_STRING` should point at the `db` service, which answers to the hostname `mongodb`.

## Data and backups

- Monitoring history is stored in MongoDB, in the `data` Docker volume.
- `backup-homelab` dumps the MongoDB database while it runs. See [`scripts/`](../../scripts/README.md).

## Things to note

- The web interface is bound to the host's loopback interface only, so reach it through a reverse proxy or a tunnel.
- MongoDB's WiredTiger cache is capped at 0.25 GB (`--wiredTigerCacheSizeGB`). Left alone, MongoDB sizes its cache from the host's total memory, which is a lot to ask of a small host that runs other things too.
- The app starts once the database container is up, and MongoDB's health check lets you see when it is actually ready to take connections.
- `pull_policy: always` makes Docker check for the pinned image on every deploy; the version itself only changes through Renovate.
