# Traefik

One Traefik per Docker host, in front of that host's web apps, with a wildcard Let's Encrypt certificate by Cloudflare
DNS-01. Why: [decision](../../knowledge/decisions/2026-12-18-traefik-on-each-docker-host.md).

| Piece | Where it is set |
|-------|-----------------|
| Container and static config (same on every host) | [`compose.yaml`](compose.yaml), [`traefik.yml`](traefik.yml), deployed by Komodo (by Ansible on the komodo host) |
| Cloudflare token, routes to services outside Docker, the `public` network (per host) | [`traefik`](../../ansible/roles/traefik) role, under `/etc/traefik`; routes from `traefik_host_routes` in host_vars |
| Routes to containers | Labels in each stack (network `public`, resolver `leresolver`) |

## Adding a host

1. Add the `traefik` role to the host's play (playbooks are per host or host group) and run it with an AWS session,
   e.g. `ansible-playbook ansible/playbooks/vms.yml --limit omv`. If the host still runs the Traefik that the old
   `home_server` repo deployed from `/etc/traefik`, the role stops it and deletes its files, so the host's apps are
   offline until step 2. Take the host out of `home_server`'s `traefik` play, or a rerun there brings it back.
2. In Komodo, create a Stack `traefik-<host>` on that server from this repo, run directory `stacks/traefik`, and deploy.
3. Give each app a LAN DNS record pointing at the host.

On `omv`, the same play's `omv` role first moves OMV's own UI off 80/443 to plain HTTP on 8000, so it is at
`http://omv.<domain>:8000` until Traefik is deployed (and whenever Traefik is down).

After rotating the Cloudflare token: rerun step 1, then redeploy the Stack (Traefik reads the token only at start).
