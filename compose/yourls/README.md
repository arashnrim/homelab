# YOURLS

YOURLS is a self-hosted URL shortener that lets you create and manage short links with your own domain.

## Services

| Service | Image    | Port          |
| :------ | :------- | :------------ |
| `app`   | `yourls` | `9004` → 8080 |
| `db`    | `mysql`  | —             |

## Configuration

- The environment variable file (`.env`) is a template; fill in or clear any sensitive values before running.
  - Required values: `YOURLS_USER`, `YOURLS_PASS`, `YOURLS_SITE`, and matching database settings (`YOURLS_DB_PASS`, `MYSQL_ROOT_PASSWORD`, and `MYSQL_DATABASE`).
  - See [YOURLS's documentation](https://yourls.org/) for supported environment variables and setup guidance.

## Data and backups

- Short links are stored in MySQL, in the `db` Docker volume.
- `backup-homelab` dumps the MySQL database while it runs. See [`scripts/`](../../scripts/README.md).

## Things to note

- The database answers to the hostname `mysql`, which is what the YOURLS image looks for by default.
