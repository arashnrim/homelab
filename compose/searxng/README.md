# SearXNG

SearXNG is a self-hosted, privacy-focused metasearch engine that aggregates results from multiple search engines while protecting your privacy. It provides an alternative to traditional search engines without tracking your searches.

## Services

| Service | Image             | Port          |
| :------ | :---------------- | :------------ |
| `app`   | `searxng/searxng` | `9006` → 8080 |

## Configuration

- No environment variable file is needed; `USER_UID` and `USER_GID` are set inline to `1000` to match typical user permissions on Linux systems.
- Settings are read from `/etc/searxng` on the host. `searxng/settings.yml` in this directory is the file to put there; it builds on SearXNG's defaults (`use_default_settings: true`) and leaves `server.secret_key` blank, so set a random value before starting.
  - See [SearXNG's documentation](https://docs.searxng.org/admin/settings/index.html) for the full list of settings.

## Data and backups

- Settings live in `/etc/searxng`, and the result cache in the `data` Docker volume.
- `backup-homelab` archives `/etc/searxng`. The cache volume can be excluded, since SearXNG rebuilds it on its own. See [`scripts/`](../../scripts/README.md).

## Things to note

- No authentication is required by default; consider adding additional security measures if you expose this service over the network.
- SearXNG's image tags are dates with a commit hash (`YYYY.M.D-<commit>`), so `renovate.json` has a rule that tells Renovate to ignore the hash when comparing versions.
