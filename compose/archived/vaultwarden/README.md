# Vaultwarden

Vaultwarden is a lightweight, self-hosted Bitwarden-compatible server. It provides secure vault storage for passwords, notes, and other secrets while remaining resource-efficient.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service  | Image                | Port        |
| :------- | :------------------- | :---------- |
| `server` | `vaultwarden/server` | `9012` → 80 |

## Configuration

- The environment variable file (`.env`) is a template; complete it (or remove any irrelevant fields) before running.
  - Set `DOMAIN` to the externally reachable URL so invites and links work correctly.
  - See [Vaultwarden's documentation](https://github.com/dani-garcia/vaultwarden) for more information on supported environment variables and expected values.

## Data and backups

- The vault is kept in the `data` volume; back it up to avoid losing it! Nothing here is backed up while the stack isn't deployed.
