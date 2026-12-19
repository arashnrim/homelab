# Linkwarden

Linkwarden is a self-hosted collaborative bookmark and article management platform. It allows you to save, organise, and share links and web articles, keeping a preserved copy of each page, with powerful search.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service       | Image                           | Port          |
| :------------ | :------------------------------ | :------------ |
| `app`         | `ghcr.io/linkwarden/linkwarden` | `9005` → 3000 |
| `db`          | `postgres`                      | —             |
| `meilisearch` | `getmeili/meilisearch`          | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - Make sure to set `NEXTAUTH_URL` and `NEXTAUTH_SECRET` for authentication to work properly.
  - `DATABASE_URL` is built inline from `POSTGRES_PASSWORD`.
  - See [Linkwarden's documentation](https://docs.linkwarden.app/) for more information on supported environment variables and expected values.

## Data and backups

- Preserved pages are kept in the `data` Docker volume, the database in `pg_data`, and the search index in `meili_data`. Nothing here is backed up while the stack isn't deployed.

## Things to note

- The app image uses the floating `latest` tag, pinned by digest.
