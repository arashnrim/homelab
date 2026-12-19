# AdGuard Home

AdGuard Home is a self-hosted DNS filtering service that acts as a network-wide ad blocker and privacy protection tool. It intercepts DNS requests and blocks ads, trackers, and malicious domains across your entire network.

## Services

| Service   | Image                 | Port         |
| :-------- | :-------------------- | :----------- |
| `adguard` | `adguard/adguardhome` | host network |

## Configuration

- No environment variables are needed; everything is configured through the web interface and saved to `/etc/adguard/conf`.
- See [AdGuard Home's documentation](https://adguard.com/en/adguardhome/overview.html) for configuration and setup guidance.

## Data and backups

- Configuration and data are kept in host directories:
  - `/etc/adguard/conf` — configuration, including your filtering rules and settings
  - `/etc/adguard/work` — working directory with filter lists and statistics
- `backup-homelab` archives both directories as bind mounts. See [`scripts/`](../../scripts/README.md).

## Things to note

- The service uses `host` network mode, so it binds straight to the host's ports rather than going through a Docker network. By default, those are:
  - DNS: `53` (for DNS queries)
  - HTTP: `3000` (for the initial setup)
  - HTTPS: `443` (for HTTPS requests)
- Make sure nothing else on the host (such as `systemd-resolved`) is already listening on port `53`.
