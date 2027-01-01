# homelab

Welcome to the repository for my home lab! This repo houses the setup and configuration files for the services running in my home lab. For more details about my current home lab and the devices that are part of it, check out [the home lab page in my digital garden](https://garden.arash.codes/projects/homelabbing).

<details>

<summary>AI-assisted development disclaimer</summary>

This repo contains contributions from agentic AI systems, primarily in large-scale migrations and experimental sessions exploring added functionality for the home lab as a whole. Because the tasks assigned to them may be risky, they were executed with strict supervision. These systems' contributions to this repo include:

- Identifying services with databases that can be joined together, with an initial rollout of Postgres 18 services;
- Writing a watchdog that restarts OrbStack on the Mac mini during any abnormal scenarios; and
- Rewriting and extensively testing the backup and restore scripts and flow.

</details>

## Getting started

This repo contains the following directories at the base for different reasons:

| Directory | Purpose                                                                                                  |
| :-------: | :------------------------------------------------------------------------------------------------------- |
| `compose` | Docker Compose files for the services I'm currently self-hosting, one directory per service              |
| `scripts` | Scripts I run on my devices, mostly backups: `backup-homelab`, `restore-homelab`, `backup-sync`, and `backup-paperless` |
| `ansible` | Host-level configuration for the devices themselves (the scripts, their schedules, and SSH hardening)    |

The `compose` directory contains applications separated by directories, such that the files needed to set them up and configure them are located in their own respective directories. Each one has a README covering its services, configuration, data and backups, and anything worth knowing. Services I no longer run are kept in `compose/archived` for reference.

1. Clone the repository or download it as a ZIP file:

   ```sh
   git clone https://github.com/arashnrim/homelab.git
   cd homelab
   ```

2. Navigate into the directory of the service you're interested in:

   ```sh
   cd compose/joplin-server # As an example — if you'd like to set up Joplin Server
   ```

3. Review any guidance messages, usually the README file, for any additional notes. If there's a `.env.template`, copy it to `.env` and fill it in.

4. Use Docker Compose to start the app:

   ```sh
   docker compose up -d
   ```

## How it all fits together

Each part of the home lab has one owner, so nothing gets changed in two places:

- **Containers** — [Komodo](compose/komodo-app/README.md) deploys the stacks in `compose/` straight from this repo. A GitHub webhook tells Komodo about every push, and it redeploys whatever changed. Komodo itself and its Periphery agents are the exception, since they can't deploy themselves; those are started by hand.
- **Image versions** — [Renovate](renovate.json) opens pull requests to bump images, using `config:best-practices`. Minor, patch, and digest updates merge automatically, and major updates wait for review. Releases less than three days old are held back when the registry gives a release date; Docker Hub does, but GHCR doesn't. `compose/archived` is ignored.
- **Hosts** — [Ansible](ansible/README.md) manages what lives on each machine outside Docker: the backup scripts, their schedules, and SSH hardening.
- **Backups** — [`backup-homelab`](scripts/README.md) takes database-aware snapshots of every host on a schedule and sends them to an encrypted rclone remote.

## Core philosophies

These are the defining principles guiding the setup and maintenance of this home lab:

- **Version pinning** — where possible, pin to a specific version tag in preference to the `latest` tag, plus the image's digest. This ensures consistency and prevents issues where newer versions may introduce breaking changes or instability. Renovate keeps the pins current, so pinning doesn't mean falling behind.
- **Git as the source of truth** — changes go through this repo, not onto a host by hand. Komodo deploys from it, and Ansible's dry runs show any drift on the hosts.
- **Documented in public** — any thoughts, experiences, and troubleshooting steps are documented in this repository in the form of README files or equivalent documentation.

## Contributing

Since the contents of this repo are meant for use in my home lab, this repo isn't accepting contributions. You're welcome to contact me through other means though if you'd like to provide some input!

## Licence

This repo is made open-source with the [MIT Licence](https://github.com/arashnrim/homelab/blob/main/LICENSE.md), meaning that you're allowed to modify and distribute the source code as well as use it for private and commercial use, provided that the licence and copyright notices are retained. For more information, visit the link above to learn more about what is permitted by the licence.
