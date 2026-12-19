# Komodo

Komodo is a self-hosted DevOps orchestration and server management platform. It pairs a central controller (Core) with a lightweight agent (Periphery) to manage deployments, monitor hosts, and run automations across your infrastructure. In this home lab, it's what deploys every other stack in `compose/`.

## Services

| Service     | Image                               | Port                    |
| :---------- | :---------------------------------- | :---------------------- |
| `app`       | `ghcr.io/moghtech/komodo-core`      | `127.0.0.1:9012` → 9120 |
| `db`        | `mongo`                             | —                       |
| `periphery` | `ghcr.io/moghtech/komodo-periphery` | —                       |

## Configuration

- The environment variable file (`.env`) is a template; fill in or clear any sensitive values before running.
  - See [Komodo's documentation](https://github.com/moghtech/komodo) for the full list of supported environment variables and configuration guidance.
- Core connects to MongoDB with `KOMODO_DB_USERNAME` and `KOMODO_DB_PASSWORD`, which also create MongoDB's root user on first start.
- `KOMODO_WEBHOOK_SECRET` is the secret GitHub signs its webhook with, so it has to match the webhook set up on the repo.
- Keep `KOMODO_PASSKEY`, `KOMODO_JWT_SECRET`, and the initial admin credentials secret.

## Data and backups

- Komodo's own data lives in MongoDB, in the `mongo_data` and `mongo_config` Docker volumes. Core and Periphery share their keys through the `keys` volume.
- Core writes its own database backups to `/etc/komodo/backups` on the host, next to `/etc/komodo/syncs`.
- `backup-homelab` dumps the MongoDB database while it runs and archives `/etc/komodo` and the `keys` volume. See [`scripts/`](../../scripts/README.md).

## Things to note

- Komodo can't deploy itself, so this stack is started by hand with `docker compose up -d`. Every service carries the `komodo.skip` label so that Komodo leaves its own containers alone (for example, when stopping all containers on a server).
- The web interface is bound to the host's loopback interface only, so reach it through a reverse proxy or a tunnel. The GitHub webhook has to be able to reach Core for pushes to trigger deploys.
- MongoDB's WiredTiger cache is capped at 0.25 GB (`--wiredTigerCacheSizeGB`) to keep its memory use in check on a small host.
- Periphery gets the Docker socket (`/var/run/docker.sock`) and the host's `/proc`, so a Komodo login is effectively root on every host it manages. Treat Komodo accounts accordingly.
