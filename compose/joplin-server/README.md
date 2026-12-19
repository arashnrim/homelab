# Joplin Server

Joplin is an open-source note-taking app that allows you to capture your thoughts and securely access them from any device. This component runs a server that allows Joplin notes to be synced to and backed up on a machine you control.

## Services

| Service | Image                              | Port            |
| :------ | :--------------------------------- | :-------------- |
| `app`   | `ghcr.io/etechonomy/joplin-server` | `22300` → 22300 |
| `db`    | `postgres`                         | `5432` → 5432   |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `APP_BASE_URL` should be the URL your Joplin clients use to reach the server.
  - See [Joplin Server's documentation](https://github.com/laurent22/joplin/blob/dev/packages/server/README.md#individual-variables) for more information on supported environment variables and expected values.

## Data and backups

- Notes are stored in Postgres, in the `pg_data` Docker volume.
- `backup-homelab` dumps the Postgres database while it runs. See [`scripts/`](../../scripts/README.md).

## Things to note

- Instead of using the official Joplin Server image (`joplin/server`), this setup uses eTechonomy's automated build of Joplin Server (`ghcr.io/etechonomy/joplin-server`). This was due to a limitation back then when the official Joplin Server builds did not include an image that supports ARM64 (the architecture of the Raspberry Pi's CPU).
- Postgres publishes port `5432` on all of the host's interfaces. The app reaches the database over the Compose network, so the published port is only needed if you want to connect to the database from outside Docker.

## Changes

- 22/11/2025: Instead of using a bind mount to store the stack's Postgres data (previously at `./data/postgres`), a volume is now used for consistency with other stacks and simplification.
