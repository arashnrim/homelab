# n8n

n8n is a fair-code workflow automation tool that allows you to connect different services and automate tasks without writing much code. It provides a visual interface for building workflows and supports hundreds of integrations.

## Services

| Service | Image       | Port          |
| :------ | :---------- | :------------ |
| `app`   | `n8nio/n8n` | `9001` → 5678 |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `WEBHOOK_URL` should be the (sub)domain of the publicly accessible n8n instance, so webhook URLs shown in the editor are correct.
  - `GENERIC_TIMEZONE` and `TZ` set the time zone for scheduled workflows and the container respectively.
  - `NODES_EXCLUDE` lists nodes to disable.
  - See [n8n's documentation](https://docs.n8n.io/hosting/configuration/environment-variables/) for more information on supported environment variables and expected values.

## Data and backups

- n8n's settings, credentials, and SQLite database are kept in the `data` Docker volume, and files for workflows to read and write in the `files` volume.
- `backup-homelab` archives both volumes, copying the SQLite database consistently. See [`scripts/`](../../scripts/README.md).

## Things to note

- The image comes from Docker Hub (`n8nio/n8n`) rather than n8n's own registry (`docker.n8n.io`), because Renovate couldn't look up digests on the latter. It's the same image either way.
- The credentials in the `data` volume are encrypted with a key that's also stored there, so keep the volume (and its backups) private.
