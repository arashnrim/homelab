# Komodo MCP Server

Model Context Protocol server for [Komodo](https://github.com/moghtech/komodo). It lets MCP-capable AI assistants list, inspect, and act on the containers, stacks, deployments, and servers that Komodo manages, over HTTP.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service             | Image                               | Port          |
| :------------------ | :---------------------------------- | :------------ |
| `komodo-mcp-server` | `ghcr.io/mp-tool/komodo-mcp-server` | `9015` → 8000 |

## Configuration

- Required values: `KOMODO_URL` (the address of Komodo Core, port `9120` by default), `KOMODO_API_KEY`, and `KOMODO_API_SECRET`. Create the API key in Komodo under a service account with the narrowest permissions that still do the job.
- Authentication is on by default (`MCP_AUTH_ENABLED=true`). Clients sign in with a Komodo account and act with that account's permissions. If the Komodo URL or credentials are missing, the server rejects every request rather than running open.
- The optional `config.toml` mount from upstream is left out; everything is configured through `.env` (copy it from `.env.template`).

## Data and backups

- The server keeps no state of its own, so there's no volume. Nothing here is backed up while the stack isn't deployed.

## Things to note

- Port `9015` is published on all host interfaces, and there's no reverse proxy or TLS in front, so traffic is plain HTTP. Keep it on the tailnet, or put it behind a reverse proxy before it goes anywhere wider.
- Destructive actions (delete, destroy, prune, and exec) need explicit confirmation in the MCP client, and the server fails closed on clients that can't prompt.
- `/health` reports that the process is running, and the image's built-in health check uses `/ready`. In a smoke test, `/ready` returned 200 even with an unreachable Komodo URL, so it isn't proof of a working Komodo connection. Confirm that with a real MCP call (for example, `komodo_health_check`).
- A blank `KOMODO_URL` makes the container exit on startup, because the server validates the URL first.
- The container is limited to 256 MB of memory and half a CPU, and runs with `no-new-privileges`.
