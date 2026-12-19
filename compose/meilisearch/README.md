# Meilisearch

Meilisearch is a fast, open-source search engine with typo tolerance, faceting, and an HTTP API. It's a good fit for adding search to your own apps, notes, or content without running a heavy search cluster.

## Services

| Service | Image                  | Port          |
| :------ | :--------------------- | :------------ |
| `app`   | `getmeili/meilisearch` | `9014` → 7700 |

## Configuration

- The environment variable file (`.env`) is the committed template, with `MEILI_MASTER_KEY` left blank. Generate the key with `openssl rand -base64 32`.
- With `MEILI_ENV=production`, Meilisearch refuses to start without a master key.
- `MEILI_NO_ANALYTICS=true` stops Meilisearch from sending usage telemetry.

## Data and backups

- Indexes are kept in the `data` Docker volume, mounted at `/meili_data`.
- `backup-homelab` archives the `data` volume. See [`scripts/`](../../scripts/README.md).

## Things to note

- Use the master key only for administration. Create scoped API keys for applications through the `/keys` endpoint.
- There's no reverse proxy or authentication layer in this stack. Anyone who can reach port `9014` can query the API, and anyone with the master key can change everything. Keep it on the tailnet or behind your proxy.
- Meilisearch's on-disk format can change between versions, so a major upgrade may need a dump and re-import. Check the release notes before merging a Renovate PR that bumps it.
