# Actual Budget

Actual Budget is a self-hosted personal finance and budgeting application. It helps you manage your finances locally with full control over your data.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                        | Port          |
| :------ | :--------------------------- | :------------ |
| `app`   | `actualbudget/actual-server` | `9005` → 5006 |

## Configuration

- No environment variables are required for basic operation.

## Data and backups

- All data is kept in the `data` Docker volume. Nothing here is backed up while the stack isn't deployed.

## Things to note

- A health check runs Actual's own health-check script every minute.
