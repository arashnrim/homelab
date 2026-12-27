# Postgres 18

One Postgres 18 server shared by the services on the same device, so there's a single version to upgrade, check, and back up. Each service gets its own database and its own limited account.

## Services

| Service       | Image               | Port |
| :------------ | :------------------ | :--- |
| `postgres-18` | `pgvector/pgvector` | —    |

## Configuration

- The environment variable file (`.env`) is a template; set `POSTGRES_PASSWORD` before running. It's the password of the `postgres` superuser and only takes effect when the volume is first created. No service should use this account.
- The image is the official Postgres one plus the pgvector extension.
  - See the [Postgres image's documentation](https://hub.docker.com/_/postgres) for more information on supported environment variables and expected values.

### Adding a service

1. Open a prompt with `docker exec -it postgres-18-db psql -U postgres`, then create the account and database, replacing `myapp`. `\password` asks for the password, which keeps it out of your shell history.

   ```sql
   CREATE ROLE myapp LOGIN;
   \password myapp
   CREATE DATABASE myapp OWNER myapp;
   REVOKE ALL ON DATABASE myapp FROM PUBLIC;
   ```

   The last line stops the other services' accounts from connecting to it.

2. In the service's `compose.yaml`, add the shared network to the container that needs the database. Keep `default` so it can still reach the rest of its own stack.

   ```yaml
   services:
     app:
       networks:
         - default
         - postgres-18

   networks:
     postgres-18:
       external: true
   ```

3. Point the service at host `postgres-18`, port 5432.

## Data and backups

- All the databases live in the `pg_data` Docker volume. Data checksums are on, so Postgres reports damaged pages instead of returning them silently.
- `backup-homelab` dumps each database separately while the server runs, so one service can be restored without touching the others. See [`scripts/`](../../scripts/README.md).

## Things to note

- Deploy this stack before any service that uses it, since it creates the `postgres-18` network.
- Restarting or upgrading this server interrupts every service that uses it.
- The service isn't called `db`, so apps that join the shared network can't mix it up with a database in their own stack.
- `shm_size` is raised because parallel queries need more than Docker's default of 64 MB, and `stop_grace_period` gives Postgres time to write everything to disk.
- The health check connects over TCP, because the temporary server that runs during first-time setup only listens on a socket.
- A new major version of Postgres can't read the old one's data, so never change this image to one. Add a stack for it instead, such as `compose/postgres-19/`, with the new number in the service, container, and network names. Both can run on the same device, so services can move over one at a time with a dump and restore.
- `restore-homelab` recreates missing accounts with the rights they had in the snapshot. When moving a service here from its own Postgres container, create a limited account first, because its old one is usually a superuser.
