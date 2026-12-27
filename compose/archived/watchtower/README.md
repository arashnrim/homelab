# Watchtower

Watchtower is a containerised solution for automating Docker image updates. It periodically checks for updated container images and automatically updates running containers with the latest versions, helping keep your services current and secure.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                   | Port |
| :------ | :---------------------- | :--- |
| `app`   | `containrrr/watchtower` | —    |

## Configuration

- Copy `.env.template` to `.env` before running. It sets the time zone, whether old images are cleaned up (`WATCHTOWER_CLEANUP`), and debug logging.
  - See [Watchtower's documentation](https://containrrr.dev/watchtower/) for more information on supported environment variables and configuration options.

## Data and backups

- Watchtower keeps no state. Nothing here is backed up while the stack isn't deployed.

## Things to note

- Watchtower needs access to the Docker daemon through the socket mount (`/var/run/docker.sock`) to manage containers.
- It has since been replaced by Renovate, which proposes version bumps as pull requests, and Komodo, which deploys them. That keeps every update reviewable and recorded in Git, rather than pulled silently.
