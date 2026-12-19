# Honcho

Honcho is an open-source memory server for AI agents. This stack follows Honcho's source Compose example: an API, a background deriver, an MCP server, PostgreSQL with pgvector, and Redis.

## Services

| Service    | Image                         | Port                    |
| :--------- | :---------------------------- | :---------------------- |
| `api`      | `ghcr.io/plastic-labs/honcho` | `127.0.0.1:9002` → 8000 |
| `deriver`  | `ghcr.io/plastic-labs/honcho` | —                       |
| `mcp`      | built from upstream's source  | `127.0.0.1:9007` → 3000 |
| `database` | `pgvector/pgvector`           | —                       |
| `redis`    | `redis`                       | —                       |

## Configuration

- The environment variable file (`.env`) is a template. Set `POSTGRES_PASSWORD` and `LLM_OPENAI_API_KEY` before starting.
  - Use a URL-safe database password (letters, digits, `-`, and `_`), because the same value is interpolated into the database connection URI.
- Honcho uses an LLM provider for memory extraction, summaries, reasoning, and embeddings. The server and database are self-hosted, but model requests still go to the configured provider unless Honcho is configured to use a compatible local endpoint.
- API authentication is off by default (`AUTH_USE_AUTH=false`).

## Data and backups

- PostgreSQL, Redis, and the (unused by default) LanceDB directory are kept in the `pg_data`, `redis_data`, and `lancedb_data` Docker volumes.
- `database/init.sql` is the matching upstream initialisation script and runs only when the PostgreSQL data volume is first created.
- `backup-homelab` dumps the PostgreSQL database while it runs and skips the Redis cache. Back up the database before upgrades or changes to existing data, too. See [`scripts/`](../../scripts/README.md).

## Things to note

- PostgreSQL uses password authentication rather than the upstream example's `trust` setting.
- The API and MCP ports are bound to the Docker host's loopback interface only, so they aren't directly reachable from another machine without a tunnel or a reviewed network or proxy change. Neither PostgreSQL nor Redis publishes a host port.
- This stack provides no TLS or reverse proxy. MCP requires a Bearer value, but Honcho accepts any non-empty value when API authentication is off — that is not meaningful access control. Loopback binding limits network exposure but doesn't protect against other local processes, so configure authentication and an appropriate access path before broader exposure.
- The API and deriver use Honcho's published image. MCP is built from upstream's MCP Dockerfile and source at the Git commit matching that release, with its Bun base image pinned. Docker BuildKit needs network access to fetch the source and dependencies, and the commit has to be bumped by hand alongside the image, since Renovate can't follow it.
- The published Honcho image doesn't include the optional LanceDB extra; pgvector remains the default.

See the [upstream Compose example](https://github.com/plastic-labs/honcho/blob/main/docker-compose.yml.example), [self-hosting guide](https://honcho.dev/docs/v3/contributing/self-hosting#from-source-docker-compose), and [MCP guide](https://honcho.dev/docs/v3/guides/integrations/mcp#run-locally).
