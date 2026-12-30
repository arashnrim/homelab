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

Run `--check` after a manual edit to spot drift. Zero changes means the managed files in scope match the repo. Check mode skips the modules’ `validate:` commands, so a dry run can miss a malformed plist, backup config or SSH fragment.

On macOS these roles use the shared `launchd_agent` role. It validates each plist before installation, reloads a changed agent and loads a missing one. Without a desktop session, activation waits until login. Before replacing a plist, the role records a pending reload in `~/.<label>.reload-pending`. It waits for the old job to disappear before loading the new definition. If activation fails, rerun the role to retry.

For SSH, keep an existing session open and verify a fresh key-based login after applying. A dry run cannot test a proposed drop-in against the full configuration until it is installed. On apply, the role checks the global settings before reload. If validation or reload fails, it restores the previous file from Ansible’s timestamped backup or removes a newly created file, then stops the rollout. The role checks the restored configuration with `sshd -t`. Check the running service separately after a reload failure.

An interrupted SSH deployment leaves `/etc/ssh/.homelab-reload-pending` so the next run retries even if the file already matches. After verifying access, you can manually prune old timestamped Ansible backups of the managed drop-in. Their names end in `~`, outside the `*.conf` include pattern.

## Roles

| Role                | Hosts | Does                                                                                                                                                                         |
| :------------------ | :---- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `backup_homelab`    | all   | Installs `scripts/*.sh` as `backup-homelab` / `restore-homelab`, writes the per-host config from `host_vars`, installs and enables the timer (Linux) or launchd agent (Mac). |
| `backup_sync`       | all   | Installs `backup-sync` and its jobs on hosts that set `backup_sync_jobs`: a config each, and a timer, a start after the snapshot (Linux) or a launchd agent (Mac). Removes the crontab entries and the `backup-paperless` job they replace. |
| `orbstack_watchdog` | macos | Installs `orbstack-watchdog` and its launchd agent, which starts OrbStack again when its engine stops.                                                                       |
| `launchd_agent`     | macos | Shared by `backup_homelab`, `backup_sync` and `orbstack_watchdog` to install, load and recover user LaunchAgents.                                                                           |
| `ssh_hardening`     | linux | One sshd drop-in (no root login, no passwords, no X11), checked with `sshd -T` before reload. One host at a time.                                                            |

Per-host settings are in `inventory/host_vars/`. The scripts and unit files are read straight from `scripts/`, so editing a script and re-running the playbook is how it reaches the hosts.

On macOS, a `backup-sync` job's schedule is in its plist, `scripts/launchd/local.backup-sync.<job>.plist`, not in `host_vars`.

## Layout

| Path            | Holds                                                                                     |
| :-------------- | :---------------------------------------------------------------------------------------- |
| `site.yml`      | The playbook: one play per role                                                           |
| `ansible.cfg`   | Defaults, including always showing diffs                                                  |
| `inventory/`    | The hosts, in a `linux` group and a `macos` group, with per-host settings in `host_vars/` |
| `roles/<role>/` | Each role's tasks, defaults, handlers, and templates                                      |
