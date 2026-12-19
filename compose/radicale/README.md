# Radicale

Radicale is a small but powerful CalDAV (calendars, to-do lists) and CardDAV (contacts) server that:

- Shares calendars and contact lists through CalDAV, CardDAV, and HTTP.
- Supports events, to-dos, journal entries, and business cards.
- Works out of the box, with no complicated setup or configuration required.
- Can limit access by authentication.
- Can secure connections with TLS.
- Works with many CalDAV and CardDAV clients.
- Stores all data on the file system in a simple folder structure.
- Can be extended with plugins.
- Is GPLv3-licensed free software.

## Services

| Service | Image                       | Port          |
| :------ | :-------------------------- | :------------ |
| `app`   | `tomsquest/docker-radicale` | `5232` → 5232 |

## Configuration

- No environment variables are needed beyond `TAKE_FILE_OWNERSHIP=false`, which is set inline.
- Configuration is read from `/etc/radicale/config` on the host, mounted read-only at `/config`. The `config/config` file in this directory is the one to put there; it turns on `htpasswd` authentication with bcrypt and stores collections under `/data/collections`.
- Authentication needs a users file next to the config. To set it up:

  1.  Check that `apache2-utils` is installed on your system; if not, install it:

      ```sh
      sudo apt install apache2-utils
      ```

  2.  Copy the config to the host directory:

      ```sh
      sudo mkdir -p /etc/radicale/config
      sudo cp ./config/config /etc/radicale/config/config
      ```

  3.  Use `htpasswd` to create a users file with a new user:

      ```sh
      sudo htpasswd -cB /etc/radicale/config/users <username>
      ```

## Data and backups

- Calendars and contacts are kept in the `data` Docker volume; the config and users file stay in `/etc/radicale/config`.
- `backup-homelab` archives both. See [`scripts/`](../../scripts/README.md).

## Things to note

- Radicale doesn't offer an official Docker image, so a community-managed one (`tomsquest/docker-radicale`) is used. See more details about this image and the configuration it supports through [its GitHub page](https://github.com/tomsquest/docker-radicale).
- The container is locked down following the image's recommendations: a read-only root filesystem, `no-new-privileges`, all capabilities dropped except the few it needs, and limits on memory and process count.
