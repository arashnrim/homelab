# Glance Agent

Glance Agent is a lightweight companion service for Glance that reports system metrics and health information to be displayed on your Glance dashboard.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image             | Port            |
| :------ | :---------------- | :-------------- |
| `agent` | `glanceapp/agent` | `27973` → 27973 |

## Configuration

- No environment variables or configuration files are required for basic operation.
- `compose.yaml` is the basic agent. `compose-storage.yaml` is the same agent with `/mnt/sda` mounted read-only at `/storage`, so the dashboard can show that disk's usage too. Pick one with `docker compose -f`.
- See [Glance's documentation](https://github.com/glanceapp/glance) for integration details with your Glance dashboard.

## Data and backups

- The agent keeps no state. Nothing here is backed up while the stack isn't deployed.

## Things to note

- Neither variant sets a restart policy, so the agent doesn't come back on its own after a reboot.
