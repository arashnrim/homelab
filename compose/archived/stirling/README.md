# Stirling-PDF

Stirling-PDF is a locally hosted web application that allows you to perform various operations on PDF files, such as splitting, merging, converting, and applying OCR. It provides a user-friendly interface for PDF manipulation without relying on external services.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                        | Port          |
| :------ | :--------------------------- | :------------ |
| `app`   | `stirlingtools/stirling-pdf` | `9004` → 8080 |

## Configuration

- Settings are inline: OCR is set to British English (`LANGS=en_GB`), extra features are on, and login is off (`SECURITY_ENABLELOGIN=false`).
- The `-fat` image variant is used, which bundles the extra dependencies some features need.

## Data and backups

- Everything is kept in host directories under `/etc/stirling`:
  - `trainingData` — OCR language packs; add more here for languages beyond the default
  - `extraConfigs` — custom configuration files
  - `customFiles` and `pipeline` — custom files and pipelines
  - `logs` — logs
- Nothing here is backed up while the stack isn't deployed.

## Things to note

- With login off, anyone who can reach port `9004` can use it, so keep it private.
- It restarts at most five times on failure (`on-failure:5`) rather than always.
