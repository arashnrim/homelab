# Karakeep

Karakeep (formerly Hoarder) is a self-hosted "bookmark everything" app. It saves links, notes, and images, fetches their content, and can tag them automatically with AI, with full-text search across everything you've saved.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service       | Image                             | Port          |
| :------------ | :-------------------------------- | :------------ |
| `app`         | `ghcr.io/karakeep-app/karakeep`   | `9010` → 3000 |
| `chrome`      | `gcr.io/zenika-hub/alpine-chrome` | —             |
| `meilisearch` | `getmeili/meilisearch`            | —             |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - Set `NEXTAUTH_SECRET` and `MEILI_MASTER_KEY` to random values, and `NEXTAUTH_URL` to the URL you reach Karakeep at.
  - `OPENAI_API_KEY` is optional, for automatic tagging.
  - See [Karakeep's documentation](https://docs.karakeep.app/) for more information on supported environment variables and expected values.

## Data and backups

- Saved content is kept in the `data` Docker volume and the search index in `meilisearch`. Nothing here is backed up while the stack isn't deployed.

## Things to note

- Headless Chrome is used internally (through `BROWSER_WEB_URL`, on port 9222) to fetch pages and take screenshots; it isn't published to the host.
- Firefly III now uses port `9010`, so reactivating this stack would conflict with it.
