---
type: Threat Model
title: External exposure and threat model
description: What may be reachable from the internet, the LAN and the management plane, the principles for each, and the design-level hardening plan.
tags: [security, exposure, threat-model, cloudflare, network]
status: draft
generated: { by: "process:claude-code", at: "2026-12-21T15:25:37Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T19:37:36Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
sources:
  - id: envoy
    resource: ../../kubernetes/apps/network/envoy-gateway/envoy.yaml
  - id: tunnel
    resource: ../../kubernetes/apps/network/cloudflare-tunnel/helmrelease.yaml
  - id: external-dns
    resource: ../../kubernetes/apps/network/cloudflare-dns/helmrelease.yaml
  - id: flux-receiver
    resource: ../../kubernetes/apps/flux-system/flux-instance/receiver.yaml
  - id: workflows
    resource: ../../.github/workflows
---

# This page is public

This repo, this bundle and every PR on it are **public**. Weaknesses that can be read from the repo itself are recorded
here, because anyone else can find them too. **Live state the repo doesn't show** (which ports are actually forwarded, actual
token scopes, firewall rules, firmware versions and patch state, key-backup locations) is tracked **privately**, never here.
See "Public bundle: document what the repo shows, keep live state private" below and rule 5 in [Conventions](../conventions.md).

# Threat model

Because the repo is public:

- Anyone can read the full config and history, including every SOPS ciphertext. Git history is permanent:
  rotating the age key doesn't make old ciphertext unreadable to someone who later gets the old key.
- So the plan is to **assume the age key might leak one day** and make sure that gains nothing from outside the home:
  1. **Nothing committed, even encrypted, grants access from the public internet.** Committed credentials only work from
     inside the home network, so the encryption is a second layer behind network access, not the only one. A credential that works from
     the internet (a cloud API token, a backup key, a tunnel token) is raised as an issue, rotated, and stored outside the repo
     (see [Where secrets go](secret-inventory.md)).
  2. That makes **network reachability the real control**, including for credentials that can't be revoked (Talos PKI, the age key itself).
  3. Nothing is reachable from the internet except through Cloudflare, ideally only after a login at Cloudflare's edge.
- The domain is not a secret. It appears in Certificate Transparency logs and public DNS. It is encrypted as `${SECRET_DOMAIN}`
  only because the upstream template did that, and it could become a plain variable.

The attackers that matter:

| Attacker | Gets in through | Limited by |
|----------|-----------------|------------|
| Internet scanner / bot | A public hostname | Cloudflare tunnel only, edge login, patching |
| Supply chain | A compromised image or chart that Renovate merges | Pinned versions, review of risky updates, in-cluster isolation |
| Someone who gets the age key | Decrypts the whole repo, history included | Nothing committed works from outside the home network |
| Compromised device on the home network | The LAN | Network segmentation (see [LAN and VLANs](../networking/lan.md)) |
| Someone with push access to `main` | Flux applies whatever lands there | GitHub account security and branch protection |

# Exposure by design

## Internet

These rules apply to **every public service**: in either cluster, and on any VM or Docker host (such as Nextcloud through the
Compose stacks' tunnel):

- It is reached only through a **Cloudflare tunnel**. No port forwards.
- The tunnel's routes are **in git**, end in a catch-all `http_status:404`, and point only at a gateway or proxy that serves
  routes meant to be public. A service is public only through a deliberate, reviewable change.
- Ideally, a login at Cloudflare's edge comes first (see Decisions below).

| Where | Public path today |
|-------|-------------------|
| Talos cluster | The cluster tunnel forwards `*.${SECRET_DOMAIN}` to **`envoy-external` only**, with a catch-all 404 ([config](../../kubernetes/apps/network/cloudflare-tunnel/helmrelease.yaml)). An app is public only if its `HTTPRoute` attaches to `envoy-external`. The public apps are listed in [Ingress and DNS](../networking/ingress-and-dns.md). The Flux webhook is one of them; it checks GitHub's HMAC signature, and a forged call can only trigger a reconcile |
| k3s cluster | No tunnel; nothing is public |
| Compose stacks | Their own tunnel ([`stacks/cloudflared`](../../stacks/cloudflared/docker-compose.yml)), whose routes are not yet in git (finding 5). See [Compose stacks](../apps/compose-stacks.md). Komodo's webhook is one of its routes: Traefik on the komodo host serves its host name for the `gitops` Procedure's listener path only ([decision](../decisions/2026-12-21-komodo-gitops-by-webhook.md)); it checks GitHub's HMAC signature, and a forged call can only run that Procedure |

Properties that hold for the Talos cluster, checked in config:

- The cluster tunnel can only reach `envoy-external`. Apps attached only to `envoy-internal` can't be reached from the internet, even if someone guesses their hostname.
- external-dns only publishes routes on `envoy-external` (`--gateway-name=envoy-external`), so internal hostnames and private IPs stay out of public DNS.
- No plaintext secret has ever been committed: every historical version of every `*.sops.yaml` / `*.enc.yaml` carries a SOPS MAC.
  `kubeconfig`, `talosconfig` and `age.key` are gitignored.
- GitHub Actions use read-only or narrow permissions. The `pull_request_target` workflow (labeler) doesn't check out PR code.

## LAN

Everything else is attached to `envoy-internal` (or Traefik) and served only on the LAN. Apps without their own login sit behind Authentik forward auth.

## Management plane

| Interface | Who should reach it |
|-----------|---------------------|
| Proxmox UI / API | Admin devices only |
| Talos API, Kubernetes APIs | Admin devices only. Holding the Talos PKI must not be enough without network access |
| Ceph | Nodes and monitoring only |
| S3 (Ceph RGW, port 7443 on each Proxmox node) | Hosts that need object storage. Each client has its own S3 user |
| RGW plain HTTP (port 7480 on each node's Ceph public address) | The Ceph mgr dashboard only; clients use 7443 |
| Omni, Dex for Omni, Docker hosts | Admin devices only |

Admin devices away from home count as admin devices only over the VPN ([Remote access](../networking/remote-access.md)):
what the Teleport network may reach is set in the gateway's firewall.

# Findings from config (2026-12 review)

Each of these can be read from the repo. Whether the live system is affected in practice (for example, whether a port is
actually forwarded) is tracked privately.

| # | Finding | Fix |
|---|---------|-----|
| 1 | **The Flux age key is loaded into the Talos cluster** (`flux-system/sops-age`), and it still decrypts the Talos PKI (`talos/talsecret.sops.yaml`). Since 2026-12-04 the Terraform secrets use a separate infra key, but their older ciphertext in history is still under the Flux key | Move the Talos PKI to the infra key, then rotate the Proxmox token and cloud-init password (see [Secrets](../gitops/secrets.md)) |
| 2 | **Authentik is attached to `envoy-external`**, so its whole surface faces the internet, admin interface included | Edge login, or move it internal (see [Identity](identity.md)) |
| 3 | **`envoy-external`'s HTTPS listener accepts routes from every namespace.** With the wildcard tunnel and external-dns, one `parentRefs` line makes an app public | `allowedRoutes.namespaces.from: Selector` with a label such as `exposure: public` |
| 4 | **No NetworkPolicies in either cluster.** A compromised public pod can reach every database, internal app and the kube API | Default-deny where apps are public, and block pod egress to the management plane |
| 5 | **The Compose stacks' tunnel** ([`stacks/cloudflared`](../../stacks/cloudflared/docker-compose.yml)) is token-based: its routes live in the Cloudflare dashboard, not git, and it runs with `network_mode: host`, so it can reach anything its host can | Keep its routes in git with a catch-all 404, or merge the tunnels |
| 6 | **Omni's config advertises SideroLink on `${HOST_PUBLIC_IP}:50180`**, which only works with an inbound port forward. That would conflict with "nothing exposed directly" | Reach Omni over the LAN or a VPN only, or retire it with the talhelper decision |
| 7 | **The Omni Dex config** ([`stacks/omni/dex.yaml`](../../stacks/omni/dex.yaml)) has a placeholder client secret and a personal email address in plaintext | Move both to environment variables, and change the client secret |
| 8 | **The Traefik dashboard** has an `IngressRoute` with no auth middleware (LAN only) | Add the `authentik` middleware, or disable it. It goes away when Traefik is retired |
| 9 | **The Traefik Cloudflare secret holds `CF_API_EMAIL` next to the token.** A scoped token doesn't need the email; the account-wide Global API Key does | Use a scoped token only (see [Where secrets go](secret-inventory.md)) |
| 10 | **The Gitea runner token is instance-level** (per its commit history), so a leaked token can register a runner for every repo | Register at org or repo level |
| 11 | **Push to `main` is cluster-admin.** Flux applies whatever lands there, and Renovate can merge minor and patch updates | Branch protection, hardware-key 2FA. Optionally, manual merges for public-facing apps |
| 12 | `.sops.yaml` sets `mac_only_encrypted: true`, so names, namespaces and kinds aren't covered by the MAC | Accepted: changing them needs push access, which is already game over |
| 13 | **Several committed credentials work from the public internet**: the Cloudflare tunnel token, the Cloudflare API tokens (unless IP-restricted), the B2 backup key, and Authentik's signing key (while Authentik is public). See [Where secrets go](secret-inventory.md) | Rotate each one and store it outside the repo, or restrict it so it only works from the home network |

# Hardening plan

These are design choices that follow from the findings above.

| Change | Why | Where |
|--------|-----|-------|
| Cloudflare Access (social login) in front of public hostnames | Unauthenticated requests never reach the origin, so an app's CVE isn't reachable from the internet | [Identity](identity.md) |
| Move internet-usable credentials out of the repo, and rotate them | Nothing committed should work from outside the home | [Where secrets go](secret-inventory.md) |
| Split the age key so no cluster can decrypt the Talos PKI or Terraform secrets | Reading `flux-system/sops-age` shouldn't unlock the hypervisor | [Secrets](../gitops/secrets.md) |
| Allow only labelled namespaces on `envoy-external` (`allowedRoutes.namespaces.from: Selector`) | Making an app public should need two deliberate changes, not one `parentRefs` line | [Ingress and DNS](../networking/ingress-and-dns.md) |
| Default-deny NetworkPolicies where apps are public, and block pod egress to the management plane | Contain a compromised public app | [Cilium](../networking/cilium.md) |
| Keep every tunnel's routes in git, with a catch-all 404 | Review the public surface in PRs | [Compose stacks](../apps/compose-stacks.md) |
| Branch protection on `main`, and hardware-key 2FA on GitHub | Push access to `main` is cluster-admin | [Flux](../gitops/flux.md) |

# Decisions

## Public apps only through Cloudflare, ideally with an edge login

- **Decided:** 2026-12-02 (goal stated by owner) · **Confidence:** confirmed · **Status:** partly in place

**Why:** Hosting apps for family rules out a VPN for them (see [Ingress and DNS](../networking/ingress-and-dns.md)).
The owner's own access to internal apps and the management plane goes over UniFi Teleport instead, which also opens no port
([Remote access](../networking/remote-access.md)).
Cloudflare's tunnel already avoids open ports. Adding **Cloudflare Access** with social login (Google/GitHub) means
an unauthenticated request never reaches the origin. Access is free for up to 50 users.

**Exceptions:** The Flux and Komodo webhooks can't log in. They stay HMAC-protected, with an Access bypass for those host names.
Mobile and API clients (the Immich app) need service tokens or a bypass, to verify.

**Trade-offs:** More dependence on Cloudflare, and a second login for family members unless the app trusts Cloudflare's identity.

## Management interfaces are never public

- **Decided:** 2026-12-02 (goal stated by owner) · **Confidence:** confirmed

**Why:** Proxmox, Talos, the Kubernetes APIs, Ceph, Omni and Docker hosts give full control of the lab, and the Talos PKI
can't be revoked. Network reachability is what stands between a leaked age key and the nodes.

**How:** No tunnel route and no port forward reaches them. Ideally they sit on a management segment that only admin devices can reach
(see [LAN and VLANs](../networking/lan.md)).

## Public bundle: document what the repo shows, keep live state private

- **Decided:** 2026-12-02 (owner) · **Confidence:** confirmed

**Why:** The repo is public. A weakness anyone can read from the config gains nothing from being hidden, and recording it
helps get it fixed. Live state the repo doesn't show is different: publishing it does tell attackers where to look.

**How:** Public: principles, architecture, plans, and anything derivable from the repo. Private: which ports are actually forwarded,
actual token scopes and permissions, firewall and inter-VLAN rules, firmware versions and patch state, where key backups are kept,
and confirmed exploitability. These go in **draft GitHub security advisories** on this repo, which stay private
unless published (never publish them). When a gap is fixed, close the advisory and document the resulting control here.
