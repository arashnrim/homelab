# Service README template

Every service in `compose/` gets a README with the same structure, so it's easy to find what you're after no matter which stack you're looking at. Copy the template below into `compose/<service>/README.md` and fill it in from the service's `compose.yaml` and `.env.template`.

## The template

```markdown
# <Service name>

<One or two sentences on what the service is and what it's for.>

## Services

| Service | Image          | Port                             |
| :------ | :------------- | :------------------------------- |
| `app`   | `<image name>` | `<host port>` → <container port> |
| `db`    | `postgres`     | —                                |

## Configuration

- Copy `.env.template` to `.env`, then complete it (or remove any irrelevant fields) before running.
  - <Variables that need a value, or that have to match each other.>
  - See [<Service>'s documentation](link) for more information on supported environment variables and expected values.

## Data and backups

- <Where the data lives: named volumes and bind mounts.>
- `backup-homelab` <dumps the database while it runs / archives the volumes / skips the cache>. See [`scripts/`](../../scripts/README.md).

## Things to note

- <Anything worth knowing: exposure, quirks, workarounds, and upgrade caveats.>

## Changes

- DD/MM/YYYY: <What changed and why.>
```

## Sections

| Section          | Required? | What goes in it                                                                                                   |
| :--------------- | :-------- | :---------------------------------------------------------------------------------------------------------------- |
| Summary          | Yes       | What the service is, in a sentence or two. No heading.                                                            |
| Services         | Yes       | One row per service in `compose.yaml`.                                                                            |
| Configuration    | Yes       | The env file and inline settings, the variables that need attention, and a link to upstream docs.                 |
| Data and backups | Yes       | Where data lives and what `backup-homelab` does with it.                                                          |
| Things to note   | Optional  | Gotchas, security caveats, and workarounds. Leave the section out if there's nothing to say.                      |
| Changes          | Optional  | Dated notes on changes worth remembering, newest last.                                                            |
| References       | Optional  | Extra upstream links, as a closing sentence ("See the … for more information.") rather than a heading of its own. |

## Conventions

- **Services table**
  - Use the Compose service name in backticks, not the container name.
  - Give the image name without its tag or digest. Renovate bumps versions, so a version written in the README would go stale; the compose file is the source of truth.
  - Write ports as host → container, e.g. `` `9011` → 8000 ``. Include the bind address when there is one (`` `127.0.0.1:9009` → 52345 ``), write "host network" for `network_mode: host`, and use — for services that publish nothing.
- **Data and backups**
  - Say what `backup-homelab` does for this stack: databases (Postgres, MariaDB/MySQL, and MongoDB) are dumped while they run, other volumes and bind mounts are archived (with SQLite copied consistently), and Redis/Valkey caches are skipped.
  - Mention anything that's better excluded in the host's backup config, such as large media libraries or caches that rebuild themselves.
- **Deployment** isn't repeated per service. Komodo deploys every stack from GitHub, as the root README explains; only call out exceptions (like Komodo itself, which is started by hand).
- **Archived services** keep the same structure, moved to `compose/archived/<service>/`, with this note straight after the summary:

  ```markdown
  > [!NOTE]
  > This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.
  ```

  Their Data and backups section ends with "Nothing here is backed up while the stack isn't deployed."

## Environment variables

- **`.env.template`** is committed. It lists the variables to set, with secrets left blank.
- **`.env`** holds the real values and is never committed. Komodo writes it from the stack's environment on every deploy; stacks started by hand need their own copy.
- Use `.env` for secrets and personal choices, such as URLs, sign-up settings, and folder paths.
- Use the compose file for fixed wiring, such as database hosts, ports, and internal addresses. Secrets appear there only as `${NAME}`.
- Set each variable in one place. If it's in both, `environment` in the compose file wins over `env_file`.
- When adding a variable, add it to `.env.template` and to the stack's environment in Komodo.

Older stacks don't all follow this yet. Bring them in line when they're next changed, since changing how a container gets its variables recreates it.

## Style

- Keep the tone relaxed and friendly, but precise.
- Use Singapore English: British spelling (e.g., "organise", "colour", and "licence" as a noun) and Oxford commas.
- Put spaces around em and en dashes ( — and – ).
- Use `##` for sections, `-` for bullets, and sentence case for headings.
- Write paragraphs on one line; don't hard-wrap them.
- Use GitHub's alert syntax for callouts (`> [!NOTE]` and `> [!WARNING]`).

## Keep it public-safe

This repo is public, so never put these in a README: IP addresses, tailnet or host names, personal filesystem paths, usernames, backup destinations, or any secret values from `.env` files. Paths that already appear in a compose file (like `/etc/<service>`) are fine.
