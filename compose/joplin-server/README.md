# Joplin Server

Joplin is an open-source note-taking app that allows you to capture your thoughts and securely access them from any device. This component runs a server that allows Joplin notes to be synced to and backed up on a machine you control.

## Services

| Service | Image                              | Port            |
| :------ | :--------------------------------- | :-------------- |
| `app`   | `ghcr.io/etechonomy/joplin-server` | `22300` → 22300 |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `POSTGRES_DATABASE` and `POSTGRES_PASSWORD` have to match the database and account created on the shared server. The host and account name are set in `compose.yaml`.
  - `APP_BASE_URL` should be the URL your Joplin clients use to reach the server.
  - See [Joplin Server's documentation](https://github.com/laurent22/joplin/blob/dev/packages/server/README.md#individual-variables) for more information on supported environment variables and expected values.

## Data and backups

- Notes and their attachments are stored in the `joplin` database on the shared [Postgres 18](../postgres-18/README.md) server.
- `backup-homelab` dumps that database while the server runs, and can restore it without touching the other services' data. See [`scripts/`](../../scripts/README.md).

## Things to note

- Deploy [`postgres-18`](../postgres-18/README.md) first, and create Joplin's account and database by following its steps for adding a service.
- Joplin logs every background task it runs to its `events` table and never clears it by default. `compose.yaml` turns on its daily cleanup, which keeps the last seven days. Syncing doesn't use this table.
- Instead of using the official Joplin Server image (`joplin/server`), this setup uses eTechonomy's automated build of Joplin Server (`ghcr.io/etechonomy/joplin-server`). This was due to a limitation back then when the official Joplin Server builds did not include an image that supports ARM64 (the architecture of the Raspberry Pi's CPU).

## Changes

- 27/12/2026: Joplin uses the shared Postgres 18 server, with an account of its own, instead of a Postgres container in this stack.
- 22/12/2026: Postgres no longer publishes port `5432` on the host. The app reaches the database over the Compose network, and backups run inside the container, so neither used it.
- 22/11/2025: Instead of using a bind mount to store the stack's Postgres data (previously at `./data/postgres`), a volume is now used for consistency with other stacks and simplification.
