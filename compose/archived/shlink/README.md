# Shlink

Shlink is a self-hosted URL shortener which provides both a REST and a CLI interface to interact with it.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image             | Port          |
| :------ | :---------------- | :------------ |
| `app`   | `shlinkio/shlink` | `9001` → 8080 |
| `db`    | `postgres`        | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - `DEFAULT_DOMAIN` and `IS_HTTPS_ENABLED` set the short domain, and the `DB_*` values have to match the `POSTGRES_*` ones, since both services read the same file.
  - See [Shlink's documentation](https://shlink.io/documentation/environment-variables/) for more information on supported environment variables and expected values.

## Data and backups

- Short links are stored in Postgres, in the `data` Docker volume. Nothing here is backed up while the stack isn't deployed.

## Things to note

- The Postgres image is pinned by digest only, with no version tag, so it's not obvious which major version the data was created with. Check before reusing the volume.
