# Home Assistant

Home Assistant is an open-source home automation platform that brings together all the smart devices in your home into one system. It provides a unified interface to monitor and control devices from various manufacturers and integrations.

## Services

| Service | Image                                   | Port         |
| :------ | :-------------------------------------- | :----------- |
| `app`   | `ghcr.io/home-assistant/home-assistant` | host network |

## Configuration

- Copy `.env.template` to `.env` before running. It only sets `TZ`; everything else is configured through the web interface and saved to the config directory.

## Data and backups

- Configuration is stored at `/etc/homelab/home_assistant/config`, which is mounted into the container and persists between restarts.
- `backup-homelab` archives the config directory as a bind mount, with Home Assistant's SQLite database copied consistently. See [`scripts/`](../../scripts/README.md).

## Things to note

- This setup uses the official Home Assistant container image running in host network mode, for compatibility with integrations that rely on network discovery. The web interface is on Home Assistant's default port, `8123`.
- The container runs in privileged mode to allow access to system resources needed for certain integrations (e.g., Z-Wave or Zigbee adapters).
- `/run/dbus` is mounted read-only so integrations that use D-Bus (such as Bluetooth) can reach the host's bus.
