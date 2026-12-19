# 13ft

13ft is a lightweight, self-hosted alternative to 12ft Ladder that helps you get past soft paywalls when reading articles. It fetches pages the way a search engine crawler would, so you can view the content directly.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                      | Port          |
| :------ | :------------------------- | :------------ |
| `app`   | `ghcr.io/wasi-master/13ft` | `9003` → 5000 |

## Configuration

- No environment variables are required for basic operation.

## Data and backups

- 13ft keeps no state, so there's no volume. Nothing here is backed up while the stack isn't deployed.
