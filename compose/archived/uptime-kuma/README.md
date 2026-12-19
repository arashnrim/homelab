# Uptime Kuma

Uptime Kuma is a self-hosted status page and uptime monitoring solution. It allows you to monitor the availability of your services and display status information to your users.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                  | Port          |
| :------ | :--------------------- | :------------ |
| `app`   | `louislam/uptime-kuma` | `9007` → 3001 |

## Configuration

- No environment variables are required for basic operation.

## Data and backups

- All monitoring data is kept in the `data` Docker volume. Nothing here is backed up while the stack isn't deployed.

## Things to note

- The Docker socket is mounted read-only so Uptime Kuma can monitor Docker containers.
- Checkmate has taken over uptime monitoring in this home lab.
