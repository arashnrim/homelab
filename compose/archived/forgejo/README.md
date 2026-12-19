# Forgejo

Forgejo is a lightweight, self-hosted Git service that provides an alternative to GitHub. It allows you to host your own repositories with a simple and intuitive web interface for version control and collaboration.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                          | Port                            |
| :------ | :----------------------------- | :------------------------------ |
| `app`   | `codeberg.org/forgejo/forgejo` | `9006` → 3000, `222` → 22 (SSH) |

## Configuration

- No environment variable file is needed; `USER_UID` and `USER_GID` are set inline to `1000` to match typical user permissions on Linux systems.
- The rest is configured through Forgejo's first-run setup page.

## Data and backups

- All data is kept in the `data` Docker volume. Nothing here is backed up while the stack isn't deployed.

## Things to note

- The host's `/etc/timezone` and `/etc/localtime` are mounted read-only so the container keeps the host's time zone.
