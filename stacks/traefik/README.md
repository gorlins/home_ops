# Traefik

One Traefik per Docker host, in front of that host's web apps, with a wildcard Let's Encrypt certificate by Cloudflare
DNS-01. Why: [decision](../../knowledge/decisions/2026-12-18-traefik-on-each-docker-host.md).

| Piece | Where it is set |
|-------|-----------------|
| Container and static config (same on every host) | [`compose.yaml`](compose.yaml), [`traefik.yml`](traefik.yml), deployed by Komodo |
| Cloudflare token, routes to services outside Docker, the `public` network (per host) | [`traefik`](../../ansible/roles/traefik) role, under `/etc/traefik`; routes from `traefik_host_routes` in host_vars |
| Routes to containers | Labels in each stack (network `public`, resolver `leresolver`) |

## Adding a host

1. `ansible-playbook ansible/playbooks/traefik.yml --limit <host>` (with an AWS session), after adding the host to
   the playbook.
2. In Komodo, create a Stack `traefik-<host>` on that server from this repo, run directory `stacks/traefik`, and deploy.
3. Give each app a LAN DNS record pointing at the host.

On `omv`, move OMV's own UI off 80/443 first (System > Workbench: port 8081, secure connection off) and disable the
certbot timer once Traefik serves it (`systemctl disable --now certbot.timer`).

After rotating the Cloudflare token: rerun step 1, then redeploy the Stack (Traefik reads the token only at start).
