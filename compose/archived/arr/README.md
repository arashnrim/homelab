# Arr Stack

The Arr Stack is a collection of media management applications that work together to automate the organisation and acquisition of movies, TV shows, and subtitles. All services route through the Gluetun VPN client for privacy and security.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

This stack includes:

- **Gluetun** — VPN client that all other services route through
- **qBittorrent** — BitTorrent client for downloading media
- **Jellyfin** — media server for streaming and managing your media library
- **Radarr** — movie management and automation
- **Sonarr** — TV show management and automation
- **Bazarr** — subtitle management and automation
- **Prowlarr** — indexer management for Radarr and Sonarr

| Service      | Image                       | Port                        |
| :----------- | :-------------------------- | :-------------------------- |
| `gluetun`    | `qmcgaw/gluetun`            | every port below            |
| `qbittorent` | `ghcr.io/hotio/qbittorrent` | `8080` → 8080 (via Gluetun) |
| `jellyfin`   | `ghcr.io/hotio/jellyfin`    | `8096` → 8096 (via Gluetun) |
| `radarr`     | `ghcr.io/hotio/radarr`      | `7878` → 7878 (via Gluetun) |
| `sonarr`     | `ghcr.io/hotio/sonarr`      | `8989` → 8989 (via Gluetun) |
| `bazarr`     | `ghcr.io/hotio/bazarr`      | `6767` → 6767 (via Gluetun) |
| `prowlarr`   | `ghcr.io/hotio/prowlarr`    | `9696` → 9696 (via Gluetun) |

## Configuration

- Copy `.env.template` to `.env` and complete it. It's required for Gluetun's VPN configuration (`VPN_SERVICE_PROVIDER`, `VPN_TYPE`, and `WIREGUARD_PRIVATE_KEY`).
  - See [Gluetun's documentation](https://github.com/qdm12/gluetun) for VPN provider setup and configuration options.
- All other services are configured inline: they run with UID/GID `1000` and UMASK `002` for consistent file permissions, and the time zone is set to `Asia/Singapore`.

## Data and backups

- Configuration directories are mounted from `/etc/<service>/config` on the host.
- Media is stored in `/mnt/sda/data/media` and shared across the services.
- Nothing here is backed up while the stack isn't deployed.

## Things to note

- Every other service uses `network_mode: "service:gluetun"`, so all of their ports are published on the `gluetun` container instead, and they lose their connection if Gluetun restarts.
- The qBittorrent service and container are named `qbittorent` (with one "r").
- qBittorrent and Jellyfin have no restart policy, so they don't come back on their own after a reboot.
- Gluetun uses the floating `latest` tag; the other images are pinned to a release. [`arr/`](arr/README.md) holds a copy of this stack with every image pinned by digest too.
