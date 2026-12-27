# Komodo Periphery

Komodo Periphery is the agent that lets Komodo manage deployments, containers, and host operations on a server. This stack is for the hosts that don't run Komodo Core; the Core host runs Periphery as part of [`komodo-app`](../komodo-app/README.md).

## Services

| Service     | Image                               | Port          |
| :---------- | :---------------------------------- | :------------ |
| `periphery` | `ghcr.io/moghtech/komodo-periphery` | `8120` → 8120 |

## Configuration

- Copy `.env.template` to `.env`, then complete it before running.
  - `PERIPHERY_CORE_ADDRESS` is the address of Komodo Core, and `PERIPHERY_ONBOARDING_KEY` and `PERIPHERY_CORE_PUBLIC_KEYS` let Periphery and Core trust each other.
  - See [Komodo's Periphery documentation](https://github.com/moghtech/komodo/blob/main/scripts/readme.md) for configuration guidance.

## Data and backups

- Komodo configuration is kept in the `/etc/komodo` host mount and the `keys` Docker volume.
- `backup-homelab` archives both. Because this stack is started from a checkout rather than from `/etc/komodo`, its compose file and `.env` are worth adding to the host's `EXTRA_PATHS`. See [`scripts/`](../../scripts/README.md).

## Things to note

- Periphery can't deploy itself, so this stack is started by hand with `docker compose up -d` on each host. The `komodo.skip` label stops Komodo from touching its own agent.
- The container requires access to the Docker socket and the host's `/proc` filesystem for Docker operations and host metrics. Treat the `.env` file, Docker socket access, and mounted configuration as sensitive.
- On a Mac with OrbStack, remove the `/proc:/proc` line from that host's compose file. OrbStack 2.3.1 refuses to start containers with it ("cannot mount into /proc"). CPU and memory stats still work without it, but Periphery can only see the processes in its own container.
