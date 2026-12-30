# Immich

Immich is a self-hosted photo and video backup solution that provides an alternative to Google Photos. It offers powerful searching, advanced machine learning capabilities, and a beautiful interface for organising and viewing your media library.

## Services

| Service | Image                                        | Port          |
| :------ | :------------------------------------------- | :------------ |
| `app`   | `ghcr.io/immich-app/immich-server`           | `2283` → 2283 |
| `ml`    | `ghcr.io/immich-app/immich-machine-learning` | —             |
| `redis` | `valkey/valkey`                              | —             |
| `db`    | `ghcr.io/immich-app/postgres`                | —             |

## Configuration

- Copy `.env.template` to `.env`, then complete it (or remove any irrelevant fields) before running.
  - `UPLOAD_LOCATION` and `DB_DATA_LOCATION` are host directories for the library and the database.
  - `EXTERNAL_LIBRARY_LOCATION` is mounted at the same path inside the container. Add `:ro` to the mount to make it read-only, or remove the line if you don't use an external library.
  - See [Immich's documentation](https://immich.app/docs/install/environment-variables) for more information on supported environment variables and expected values.

## Data and backups

- The library lives in `UPLOAD_LOCATION` and the database in `DB_DATA_LOCATION`, both bind mounts. Machine learning models are cached in the `model-cache` Docker volume, and the server's own cache (mostly reverse-geocoding data, from v4 on) in the `cache` volume.
- `backup-homelab` dumps the Postgres database while it runs and skips the Valkey cache. A large photo library is better excluded in the host's backup config and synced on its own after the snapshot, with [`backup-sync`](../../scripts/README.md#large-directories). The model cache and `cache` volume can be excluded since they're rebuilt on demand. See [`scripts/`](../../scripts/README.md).
- To restore, bring back both the photos and the database, in the order described in [Restore: Immich](../../scripts/README.md#immich).

## Things to note

- The `ml` service handles smart search and face recognition. Immich looks for it at `immich-machine-learning` by default, so `IMMICH_CONFIG_MACHINE_LEARNING_URLS` in the Compose file points it at `ml` instead. Upstream's Compose file can enable hardware acceleration for transcoding and machine learning inference through `extends` sections (e.g., `nvenc`, `quicksync`, or `vaapi` for transcoding; `cuda`, `rocm`, or `openvino` for machine learning); those aren't included here.
- The database uses Immich's own Postgres image with the vector extensions it needs, and Valkey stands in for Redis.
- Faced a weird peculiarity where the Immich web app wouldn't start because it couldn't find the database — it tried connecting to something with the hostname `database`, but to no avail. As a fix, the hostname `immich-db` has been assigned to the database container manually, and this seems to work for now!
