# Ansible

This directory contains host-level config for the home lab — the files that live on each machine outside Docker. The playbook is designed to be run from one of the home lab devices over Tailscale, managing itself along the way too (it runs against itself locally rather than over SSH).

## Ownership breakdown

| Layer                                                                             | Owner               | Not Ansible's job because                     |
| :-------------------------------------------------------------------------------- | :------------------ | :-------------------------------------------- |
| Compose stacks (`compose/`), containers                                           | Komodo, from GitHub | Komodo already deploys and reconciles them    |
| Image versions                                                                    | Renovate            | Renovate already opens the PRs                |
| Package updates (Debian, Docker, Tailscale)                                       | unattended-upgrades | Ansible writes its config, never runs upgrade |
| App data                                                                          | `backup-homelab`    |                                               |
| Host files: scripts in `~/.local/bin`, systemd and launchd units, `/etc` drop-ins | **Ansible**         |                                               |

## Setting up

Install Ansible on one of the home lab devices, then test if Ansible is able to establish a connection to all of the hosts.

```sh
uv tool install ansible-core
cd ansible
ansible all -m ping
```

## Running the playbook

> [!WARNING]
> Be careful! Running the playbook will make changes to sensitive components of the host systems, including SSH, and will schedule jobs ahead of time. Make sure that this is what you want before proceeding.

You are recommended to always dry-run first with `--check` to show each change as a diff so you know what will change:

```sh
ansible-playbook site.yml --check              # what would change, everywhere
ansible-playbook site.yml --check -l rpi       # one host
ansible-playbook site.yml -t backup            # apply one role (tags: backup, orbstack, ssh)
```

The backup role deploys `scripts/` straight from your working tree, so a real run refuses to start while any file it deploys has uncommitted changes. Commit first, or pass `-e backup_homelab_allow_dirty=true` for a one-off test. A `--check` run still goes ahead and warns, so you can see what the uncommitted edits would change.

A `--check` run that reports no changes means the hosts match the repo. Run one after editing anything on a host by hand, to see the drift.

## Roles

| Role                | Hosts | Does                                                                                                                                                                         |
| :------------------ | :---- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `backup_homelab`    | all   | Installs `scripts/*.sh` as `backup-homelab` / `restore-homelab`, writes the per-host config from `host_vars`, installs and enables the timer (Linux) or launchd agent (Mac). |
| `orbstack_watchdog` | macos | Installs `orbstack-watchdog` and its launchd agent, which starts OrbStack again when its engine stops.                                                                       |
| `ssh_hardening`     | linux | One sshd drop-in (no root login, no passwords, no X11), validated before reload, then checked with `sshd -T`. One host at a time.                                            |

Per-host settings are in `inventory/host_vars/`. The scripts and unit files are read straight from `scripts/`, so editing a script and re-running the playbook is how it reaches the hosts.

`backup-paperless` isn't managed here; it's installed by hand on the one host that runs Paperless-ngx. See [`scripts/`](../scripts/README.md#paperless-export).

## Layout

| Path            | Holds                                                                                     |
| :-------------- | :---------------------------------------------------------------------------------------- |
| `site.yml`      | The playbook: one play per role                                                           |
| `ansible.cfg`   | Defaults, including always showing diffs                                                  |
| `inventory/`    | The hosts, in a `linux` group and a `macos` group, with per-host settings in `host_vars/` |
| `roles/<role>/` | Each role's tasks, defaults, handlers, and templates                                      |
