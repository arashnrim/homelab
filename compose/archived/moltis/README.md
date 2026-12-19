# Moltis

Moltis is a self-hosted AI gateway and agent platform built in Rust. It provides a unified interface to multiple LLM providers with built-in features for voice I/O, memory management, scheduling, multi-channel communication (Telegram, Discord, and Teams), and sandboxed tool execution. Everything runs locally with a focus on security, auditability, and control.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                       | Port                             |
| :------ | :-------------------------- | :------------------------------- |
| `app`   | `ghcr.io/moltis-org/moltis` | `13131` → 13131, `13132` → 13132 |

## Configuration

- No environment variables are needed; initial setup happens in the web interface, where you set your password or register a passkey.
  - See [Moltis's documentation](https://docs.moltis.org/) for more information on configuration, features, and usage.
- Supports multiple LLM providers (OpenAI, GitHub Copilot, and local models) and various integrations (MCP servers, Telegram, Discord, etc.).

## Data and backups

- Sessions, memory, and settings are kept in the `data` and `config` Docker volumes. Nothing here is backed up while the stack isn't deployed.

## Things to note

- Port `13131` serves the web interface, and `13132` is used for WebSocket connections.
- The container mounts `/var/run/docker.sock` to run tools in isolated containers, which effectively gives it root on the host.
