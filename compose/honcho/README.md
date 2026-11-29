# Honcho

Honcho is an open-source memory server for AI agents. This stack follows Honcho's source Compose example: an API, background deriver, MCP server, PostgreSQL with pgvector, and Redis.

# Things to note

- `.env` is a template. Set `POSTGRES_PASSWORD` and `LLM_OPENAI_API_KEY` before starting. Use a URL-safe database password (letters, digits, `-` and `_`), because the same value is interpolated into the database connection URI. PostgreSQL uses password authentication rather than the upstream example's `trust` setting.
- Honcho uses an LLM provider for memory extraction, summaries, reasoning, and embeddings. The server and database are self-hosted, but model requests still go to the configured provider unless Honcho is configured to use a compatible local endpoint.
- The API and MCP ports are bound to the Docker host's loopback interface only: `9002` for the API and `9007` for MCP. They are not directly reachable from another machine without a tunnel or a reviewed network/proxy change. Neither PostgreSQL nor Redis publishes a host port.
- API authentication is disabled by default (`AUTH_USE_AUTH=false`), and this stack provides no TLS or reverse proxy. MCP requires a Bearer value, but Honcho accepts any non-empty value when API authentication is disabled; that is not meaningful access control. Loopback binding limits network exposure but does not protect against other local processes. Configure authentication and an appropriate access path before broader exposure.
- PostgreSQL and Redis persist in named Docker volumes. The `database/init.sql` file is the matching upstream initialisation script and runs only when the PostgreSQL data volume is first created. Back up the database before upgrades or changes to existing data.
- The API and deriver use Honcho's published image pinned to v3.6.1. MCP uses upstream's MCP Dockerfile and source at the matching Git commit; its Bun base image is pinned. Docker BuildKit needs network access to fetch the source and dependencies. The published Honcho image does not include the optional LanceDB extra; pgvector remains the default.

See the [upstream Compose example](https://github.com/plastic-labs/honcho/blob/v3.6.1/docker-compose.yml.example), [self-hosting guide](https://honcho.dev/docs/v3/contributing/self-hosting#from-source-docker-compose), and [MCP guide](https://honcho.dev/docs/v3/guides/integrations/mcp#run-locally).
