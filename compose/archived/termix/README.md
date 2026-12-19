# Termix

Termix is a self-hosted, web-based server management platform. It provides SSH terminals, SSH tunnels, and remote file management for your servers, all through your browser.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                    | Port          |
| :------ | :----------------------- | :------------ |
| `app`   | `ghcr.io/lukegus/termix` | `9013` → 8080 |

## Configuration

- No environment variable file is required; the only setting, `PORT`, is inline.
- See [Termix's documentation](https://github.com/lukegus/termix) for more information on usage and features.

## Data and backups

- Saved hosts, credentials, and settings are kept in the `data` volume. Nothing here is backed up while the stack isn't deployed.

## Things to note

- The `data` volume holds SSH credentials for your servers, so treat it (and access to the web interface) as sensitive.
