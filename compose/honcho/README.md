# Honcho

Honcho is an open-source memory server for AI agents. This stack follows Honcho's source Compose example: an API, a background deriver, an MCP server, and Redis. Its database is on the shared [Postgres 18](../postgres-18/README.md) server.

## Services

| Service    | Image                         | Port                    |
| :--------- | :---------------------------- | :---------------------- |
| `api`      | `ghcr.io/plastic-labs/honcho` | `127.0.0.1:9002` → 8000 |
| `deriver`  | `ghcr.io/plastic-labs/honcho` | —                       |
| `mcp`      | built from upstream's source  | `127.0.0.1:9007` → 3000 |
| `redis`    | `redis`                       | —                       |

## Configuration

- Copy `.env.template` to `.env`, then set `POSTGRES_PASSWORD` and `LLM_OPENAI_API_KEY` before starting.
  - `POSTGRES_PASSWORD` has to match the password of Honcho's account on the shared server.
  - Use a URL-safe database password (letters, digits, `-`, and `_`), because the same value is interpolated into the database connection URI.
- Honcho uses an LLM provider for memory extraction, summaries, reasoning, and embeddings. The server and database are self-hosted, but model requests still go to the configured provider unless Honcho is configured to use a compatible local endpoint.
- API authentication is off by default (`AUTH_USE_AUTH=false`).

## Data and backups

- Honcho's memories are stored in the `honcho` database on the shared [Postgres 18](../postgres-18/README.md) server. Redis and the (unused by default) LanceDB directory are kept in the `redis_data` and `lancedb_data` Docker volumes.
- `backup-homelab` dumps the database while the server runs and skips the Redis cache. Back up the database before upgrades or changes to existing data, too. See [`scripts/`](../../scripts/README.md).

## Things to note

- Deploy [`postgres-18`](../postgres-18/README.md) first, and create Honcho's account and database by following its steps for adding a service. Then add the extensions Honcho needs, since its limited account can't create all of them itself:

  ```bash
  docker exec postgres-18-db psql -U postgres -d honcho -c 'CREATE EXTENSION vector' -c 'CREATE EXTENSION pg_trgm' -c 'CREATE EXTENSION btree_gin'
  ```

- The API and deriver don't wait for the database, so they may restart a few times when the shared server isn't ready.
- Honcho downloads its tokeniser files the first time it needs them after its container is created, so it needs internet access to start.
- The API and MCP ports are bound to the Docker host's loopback interface only, so they aren't directly reachable from another machine without a tunnel or a reviewed network or proxy change. Neither the shared Postgres server nor Redis publishes a host port.
- This stack provides no TLS or reverse proxy. MCP requires a Bearer value, but Honcho accepts any non-empty value when API authentication is off — that is not meaningful access control. Loopback binding limits network exposure but doesn't protect against other local processes, so configure authentication and an appropriate access path before broader exposure.
- The API and deriver use Honcho's published image. MCP is built from upstream's MCP Dockerfile and source at the Git commit matching that release, with its Bun base image pinned. Docker BuildKit needs network access to fetch the source and dependencies, and the commit has to be bumped by hand alongside the image, since Renovate can't follow it.
- The published Honcho image doesn't include the optional LanceDB extra; pgvector remains the default.

See the [upstream Compose example](https://github.com/plastic-labs/honcho/blob/main/docker-compose.yml.example), [self-hosting guide](https://honcho.dev/docs/v3/contributing/self-hosting#from-source-docker-compose), and [MCP guide](https://honcho.dev/docs/v3/guides/integrations/mcp#run-locally).
