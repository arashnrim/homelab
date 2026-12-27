# Ratchet

Ratchet is an internal tool designed to assist with day-to-day mechanic work. It's made up of a Telegram bot, an API, and a Drizzle Gateway for browsing the database.

## Services

| Service   | Image                           | Port                        |
| :-------- | :------------------------------ | :-------------------------- |
| `app`     | `ghcr.io/arashnrim/ratchet/bot` | —                           |
| `api`     | `ghcr.io/arashnrim/ratchet/api` | `API_PORT` (default `3000`) |
| `gateway` | `ghcr.io/drizzle-team/gateway`  | `4983` → 4983               |

## Configuration

- Copy `.env.template` to `.env`, then complete it before running.
  - `TELEGRAM_BOT_TOKEN` and `TELEGRAM_WHITELISTED_USERNAMES` set up the bot and who may use it.
  - `RATCHET_DATA_DIR` is where Ratchet keeps its data, including the SQLite database. It has to match the `/var/lib/ratchet` mount.
  - `API_TOKEN` is what clients use to sign in to the API, which won't start without it.
  - `MASTERPASS` protects Drizzle Gateway; set a strong value.
- `API_PORT` picks the API's port on both the host and the container, and defaults to `3000`.

## Data and backups

- All three services share the SQLite database in `/var/lib/ratchet` on the host. Drizzle Gateway keeps its own settings in the `gateway` Docker volume.
- `backup-homelab` archives `/var/lib/ratchet`, copying the SQLite database consistently, and the `gateway` volume. See [`scripts/`](../../scripts/README.md).

## Things to note

- Drizzle Gateway gives full read and write access to the database, so keep port `4983` private.
