# Continuwuity

Continuwuity is a lightweight, high-performance Matrix homeserver. This stack stores its database and media in a Docker volume, and a dedicated Unbound resolver provides DNS caching for federation traffic.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                                            | Port          |
| :------ | :----------------------------------------------- | :------------ |
| `app`   | `forgejo.ellis.link/continuwuation/continuwuity` | `9006` → 8008 |
| `dns`   | `klutchell/unbound`                              | —             |

## Configuration

- Copy `.env.template` to `.env`.
- Set `CONTINUWUITY_SERVER_NAME` in `.env` or the stack's runtime environment before starting. This is the stable Matrix homeserver domain and shouldn't be changed after users and rooms have been created. It doesn't have to be the hostname used to reach the service, but that domain must be configured for Matrix federation if federation is required.
- The rest of `.env` sets the `.well-known` delegation, the database path, and the listen address and port.

## Data and backups

- The `data` Docker volume is mounted at `/var/lib/continuwuity` and holds the homeserver database and media files. Back it up before upgrades or other maintenance.
- The `unbound_data` Docker volume keeps Unbound's DNSSEC trust-anchor state under `/var/unbound`; cached answers themselves don't survive container restarts.
- Nothing here is backed up while the stack isn't deployed.

## Things to note

- Docker publishes port `9006` on all host interfaces by default. This stack has no TLS or reverse proxy, so restrict direct access or put it behind a reverse proxy.
- Continuwuity's upstream [DNS tuning guide](https://continuwuity.org/guides/dns.html) recommends a dedicated caching resolver, because Docker's bridge DNS can struggle under Matrix federation query load. This stack runs Unbound on the private Compose network at `10.10.10.20`, and the app mounts this directory's `resolv.conf` (copied to `/etc/continuwuity/resolv.conf` on the host) as its `/etc/resolv.conf`. The resolver's DNS port isn't published to the host.
- The `dns` network uses the fixed subnet `10.10.10.0/24`. Check it doesn't overlap with the host's other Docker networks and routes before starting the stack.
- Compose starts Unbound before Continuwuity, but `depends_on` doesn't wait for DNS readiness, and no health check is configured.
- Unbound performs recursive DNS resolution, so it makes outbound DNS queries.
- Mounting a custom `/etc/resolv.conf` bypasses Docker's embedded DNS for the Continuwuity container, so it can't resolve other containers by Compose service name. If appservices or other container-hostname dependencies are added later, give them static IPs and configure them accordingly, or revise the DNS design.

## Getting started

1. Set `CONTINUWUITY_SERVER_NAME` in the environment configured for the stack.
2. Start the service:

   ```sh
   docker compose up -d
   ```

3. Follow the logs if needed:

   ```sh
   docker compose logs -f app dns
   ```

Stop the stack with `docker compose down`. This removes the containers and project network but keeps the named volumes.

See the [Continuwuity repository](https://forgejo.ellis.link/continuwuation/continuwuity), [Continuwuity DNS tuning guide](https://continuwuity.org/guides/dns.html), [Unbound image source](https://github.com/klutchell/unbound-docker), and [Matrix federation documentation](https://matrix.org/docs/older/server-server-api/) for more information.
