# Glance

Glance is a self-hosted dashboard that brings feeds and information together at a glance. It provides a customisable homepage with widgets for RSS feeds, videos, calendars, and more.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image              | Port          |
| :------ | :----------------- | :------------ |
| `app`   | `glanceapp/glance` | `9000` → 8080 |

## Configuration

- Configuration is file-based: `config/glance.yml` in this directory goes in `/etc/glance/config` on the host, which is mounted at `/app/config` in the container.
  - See [Glance's documentation](https://github.com/glanceapp/glance) for more information on widget configuration and customisation options.
- No database or environment variables are needed.

## Data and backups

- The only state is the config directory. Nothing here is backed up while the stack isn't deployed.
