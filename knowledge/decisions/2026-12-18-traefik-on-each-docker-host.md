---
type: Decision
title: Traefik on each Docker host, in front of OMV's UI and plugins too
description: "Every Docker host runs its own Traefik from one Komodo stack in git, with per-host files (Cloudflare token, routes to host services) from Ansible; on omv it takes 443 and serves OMV's UI, its plugins and Backrest; supersedes certbot plus the OMV RPC hook."
tags: [decision, networking, tls, docker, nas, ansible]
status: stable
x-home-ops-decided: 2026-12-18
x-home-ops-confidence: confirmed
x-home-ops-supersedes: [2026-12-18-omv-certificate-from-certbot-on-the-host.md]
generated: { by: "process:claude-code", at: "2026-12-18T14:22:00Z" }
sources:
  - id: role
    resource: ../../ansible/roles/traefik
  - id: playbook
    resource: ../../ansible/playbooks/traefik.yml
  - id: stack
    resource: ../../stacks/traefik
  - id: topic
    resource: ../hardware/ansible.md
  - id: omv-filebrowser
    resource: https://github.com/openmediavault/openmediavault/tree/master/deb/openmediavault-filebrowser
    title: OMV's File Browser plugin (podman, default port 3670)
---

# Context and problem

[OMV's certificate](2026-12-18-omv-certificate-from-certbot-on-the-host.md) chose certbot on the NAS with a hook that
imports each renewal into OMV, over a reverse proxy, and said to revisit that if the NAS needed HTTPS for more web apps.
The same day Backrest was placed on the NAS as a Komodo stack
([decision](2026-12-18-backrest-komodo-stack-with-its-own-mounts.md)), and the owner wanted it at
`backrest.<domain>`. The owner also wants OMV features that are unused today because each listens on its own port
(File Browser, 3670; other plugins such as PhotoPrism and WeTTY likewise) behind names instead.

The other Docker hosts (`docker`, `komodo`) already run a Traefik each, from the private repo's Ansible role: container
labels route apps, network `public`, resolver `leresolver`, a wildcard certificate by Cloudflare DNS-01. Komodo Core's
own labels expect it.

# Considered options

1. **Traefik on each Docker host**, one role in git: on `omv` it takes 443 and OMV's nginx moves behind it.
2. **One shared Traefik** on one host, routing to the others with hand-written file-provider routes.
3. **OMV's nginx**, with an extra site per app and more names on certbot's certificate.

# Outcome

**Option 1** (the owner, 2026-12-18). Each host's apps are routed by their own labels on that host, and no host's UIs
depend on another host being up. It is also the pattern the other Docker hosts already follow, so porting the private
repo's role covers them too.

- **Split between Komodo and Ansible** (the owner): what is the same on every host, the compose file and Traefik's
  static config, is one stack in git ([`stacks/traefik`](../../stacks/traefik)) that Komodo deploys as one Stack per
  host. What differs per host is written by the [`traefik`](../../ansible/roles/traefik) role under `/etc/traefik`: the
  Cloudflare token from Parameter Store (as certbot's was), the routes to services outside Docker, and the `public`
  network. Komodo's own UI is behind the komodo host's Traefik, but Core's local Periphery doesn't go through it, so
  Komodo can still redeploy a broken Traefik there; other agents reconnect once it is back.
- No dashboard (no login of its own); HTTP redirects to HTTPS; the wildcard certificate is the default for every
  router.
- Traefik uses the host's network, so services on the host outside Docker (OMV's nginx, its podman plugins) are at
  `localhost`; containers are reached on the `public` network. Host routes are in a watched directory, so a change
  applies without a redeploy.
- Services on a host outside Docker are listed in `traefik_host_routes` and served through the file provider. On `omv`:
  OMV's UI (moved to plain HTTP on 8081) and the File Browser plugin (3670). More plugins are one list entry each, after
  they are enabled in OMV's UI on a free port without a certificate.
- certbot and the `omv` role's RPC hook are switched off in `vms.yml` but stay in git as a reference.
- The playbook targets `omv` only for now; `docker` and `komodo` move to it from the private repo's role later
  (same project path and names).

Why not the others:

- **2, one shared Traefik:** every UI would go down with that one host, the routes to other hosts are hand-written
  rather than labels, and the hop to them is plain HTTP on the LAN.
- **3, OMV's nginx:** no new proxy, but each app means editing an appliance's nginx config and the certificate's
  names, and Docker apps on the NAS would still need their own ports.

# Consequences

- Good: one role for every Docker host; new apps on the NAS (Docker or OMV plugin) get a name and HTTPS by a label or
  one list entry.
- Good: the certificate is renewed by Traefik itself; no hook depends on OMV's RPC names.
- Bad: OMV's UI now depends on Docker and the Traefik container. If either is down, the UI is still reachable at
  `http://<omv>:8081`.
- Bad: the Cloudflare token stays on the NAS's disk, as with certbot.
- Bad: each new name needs a LAN DNS record pointing at its host (k8s-gateway answers only for the Talos cluster).
- Moving OMV over is a one-time sequence: set OMV's UI to port 8081 with secure connection off (System > Workbench),
  run `playbooks/traefik.yml --limit omv`, deploy the Stack from Komodo, then disable the certbot timer on `omv`.

# Confirmation

On `omv`, port 443 is Traefik's, and `omv.<domain>`, `backrest.<domain>` and `filebrowser.<domain>` all serve the
wildcard certificate.
