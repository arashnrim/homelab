# Firefly III

Firefly III is a self-hosted personal finance manager for tracking expenses, income, budgets, and more.

## Things to note

- This stack follows the official Firefly III Docker Compose example's three-service layout: the app, MariaDB, and the scheduled cron caller. The Data Importer is a separate optional installation and is not included here.
- The app image is pinned to the latest stable Firefly III release at the time this was updated. The tag and multi-platform image-index digest are both pinned.
- The web interface is published on host port `9010` and the container listens on `8080`. Port `9010` was checked against the ThinkCentre's Docker containers and TCP listeners; recheck before deployment if anything changes. The archived Karakeep definition also uses this port, so reactivating both stacks would conflict.
- Before running, fill the required values in `.env` and `.db.env`. Set a random `APP_KEY` of exactly 32 characters and a `STATIC_CRON_TOKEN` of exactly 32 characters in `.env`. Set `DB_PASSWORD` in `.env` to the same value as `MYSQL_PASSWORD` in `.db.env`. Set `SITE_OWNER`, `APP_URL`, and `TZ` for the intended deployment. Do not run with the blank template credentials.
- MariaDB is pinned to `12.3.4`, the current latest LTS release and the version resolved by the official image's `lts` tag at the time this was checked. Alpine is pinned to the latest stable `3.25.0` release. Both use multi-platform image-index digests instead of floating tags. The MariaDB service loads its database-specific variables from `.db.env`, separate from the Firefly application environment.
- Uploaded files and MariaDB data persist in the named `upload` and `db` Docker volumes. The Compose volume keys are retained from the archived stack to preserve its existing volume naming.
- Docker publishes port `9010` on the host's interfaces by default. Firefly III has its own user authentication, but this stack does not add a reverse proxy or TLS; keep access private or put it behind a properly configured HTTPS proxy before exposing it beyond a trusted network.

Official references:

- [Firefly III Docker installation guide](https://docs.firefly-iii.org/how-to/firefly-iii/installation/docker/)
- [Official Firefly III Docker Compose example](https://raw.githubusercontent.com/firefly-iii/docker/main/docker-compose.yml)
