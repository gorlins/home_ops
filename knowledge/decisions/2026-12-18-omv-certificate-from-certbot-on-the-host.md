---
type: Decision
title: "Superseded: OMV's web UI certificate comes from certbot on the NAS, imported through OMV's RPC"
description: "Superseded by Traefik on each Docker host (2026-12-18-traefik-on-each-docker-host.md). Was: certbot on the OMV host renews a Let's Encrypt certificate by Cloudflare DNS-01 and a deploy hook imports it into OMV; no reverse proxy in front of OMV. First Ansible role to read AWS Parameter Store."
tags: [decision, nas, tls, ansible, secrets]
status: deprecated
superseded_by: 2026-12-18-traefik-on-each-docker-host.md
x-home-ops-decided: 2026-12-18
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-18T03:50:51Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-18T13:00:24Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-18T03:48:12Z", x-home-ops-via: pr }
sources:
  - id: role
    resource: https://github.com/gorlins/home_ops/tree/ab339a43be8c71e8f44ad8c5d9824c07bba8fb2d/ansible/roles/certbot
  - id: omv-role
    resource: https://github.com/gorlins/home_ops/tree/ab339a43be8c71e8f44ad8c5d9824c07bba8fb2d/ansible/roles/omv
  - id: topic
    resource: ../hardware/ansible.md
  - id: parameter-store
    resource: 2026-12-12-internet-credentials-in-aws-parameter-store.md
---

# Context and problem

The OMV web UI's Let's Encrypt certificate expired. The private repo's `certbot` role installed certbot as a snap and
issued a certificate once, but OMV serves certificates from its own config database (System > Certificates > SSL),
not from `/etc/letsencrypt`. Nothing copied renewed certificates into OMV, so the UI kept the first one until it lapsed.
OMV has no ACME client of its own: the `openmediavault-letsencrypt` plugin was dropped after OMV 5, and OMV's
author points people at a reverse proxy instead. The owner asked whether a reverse proxy would be simpler than a hook.

# Considered options

1. **Certbot on the host, deploy hook into OMV.** Debian's `certbot` package with the Cloudflare plugin renews on its
   own timer. A short shell hook updates OMV's certificate object through `omv-rpc` (the same call the UI makes) and applies
   only the `certificates` and `nginx` modules. OMV's own nginx keeps serving the UI.
2. **A reverse proxy container on the NAS** (Traefik or Caddy, e.g. through OMV's compose plugin). The proxy gets the
   certificate itself, but OMV's nginx has to move off 443, the Cloudflare token still lives on the host, and the UI
   then depends on Docker and a container that also needs updating. Caddy needs a custom build for Cloudflare.
3. **Route through the Talos cluster** (an `HTTPRoute` on `envoy-internal` to an external backend). No certificate on the
   NAS and no new copy of the token, since cert-manager's wildcard already renews. But the NAS UI would be unreachable
   whenever the cluster is down, which is when you most want it, and the hop from Envoy to OMV is plain HTTP on the LAN.

# Outcome

Option 1. A generic `certbot` role gets and renews the certificate, and an `omv` role adds the hook into OMV
(both on `omv`, named in `vms.yml`), so certbot can serve other hosts without OMV in it. It is the smallest change that keeps the NAS
independent of the clusters, matching the Proxmox nodes, which also hold their own ACME certificates. The hook is a short
shell script and idempotent, and Ansible runs it on every play, so a host whose OMV copy fell behind catches up.
Picking the certificate for the UI stays a one-time setting in OMV's UI (settings made in a UI built for the job may
live on the host).

If the NAS later needs HTTPS for more web apps (e.g. Backrest), revisit option 2: a proxy that serves several apps earns
its extra parts, and OMV's UI could sit behind it too.

The Cloudflare token is read on the controller from Parameter Store with the admin's own AWS session (`aws` CLI) and
written only to the host's `/etc/letsencrypt/cloudflare.ini`. It is the token cert-manager, external-dns and Traefik
share (`/home-ops/kubernetes/cloudflare/CF_DNS_API_TOKEN`), so it stays one credential to rotate. Ansible had no way to
read Parameter Store before; this is the first role that does.

# Consequences

- Good: renewal needs nothing but the host itself and Cloudflare; a cluster outage doesn't touch the NAS UI.
- Good: no new credential, and none in git.
- Bad: a token that can edit the whole zone's DNS sits on the NAS's disk, as before. Cloudflare tokens can't be limited
  to one record name.
- Bad: running the role needs a working AWS session on the controller.
- Bad: `omv-rpc` takes parameters only as an argument, so the private key is briefly in the process list for
  other local users; the NAS has none.
- Bad: the hook depends on OMV's RPC names (`CertificateMgmt.set`, `Config.applyChanges`), which an OMV major release could change.

# Confirmation

`openssl s_client -connect <omv>:443` shows a certificate that `certbot certificates` on the host also lists, and
`systemctl list-timers certbot.timer` shows a next run.
