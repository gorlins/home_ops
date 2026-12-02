---
type: Threat Model
title: External exposure and threat model
description: What may be reachable from the internet, the LAN and the management plane, the principles for each, and the design-level hardening plan.
tags: [security, exposure, threat-model, cloudflare, network]
status: draft
generated: { by: "process:claude-code", at: "2026-12-02T20:00:00Z" }
sources:
  - id: envoy
    resource: ../../kubernetes/apps/network/envoy-gateway/app/envoy.yaml
  - id: tunnel
    resource: ../../kubernetes/apps/network/cloudflare-tunnel/app/helmrelease.yaml
  - id: external-dns
    resource: ../../kubernetes/apps/network/cloudflare-dns/app/helmrelease.yaml
  - id: flux-receiver
    resource: ../../kubernetes/apps/flux-system/flux-instance/app/receiver.yaml
  - id: workflows
    resource: ../../.github/workflows
---

# This page is public

This repo, this bundle and every PR on it are **public**. Weaknesses that can be read from the repo itself are recorded
here, because anyone else can find them too. **Live state the repo doesn't show** (which ports are actually forwarded, actual
token scopes, firewall rules, device models and firmware, key-backup locations) is tracked **privately**, never here.
See "Public bundle: document what the repo shows, keep live state private" below and rule 5 in [Conventions](../conventions.md).

# Threat model

Because the repo is public:

- Anyone can read the full config and history, including every SOPS ciphertext. Git history is permanent:
  rotating the age key doesn't make old ciphertext unreadable to someone who later gets the old key.
- So the plan is to **assume the age key might leak one day** and keep the damage small:
  1. Committed credentials are revocable, narrowly scoped app tokens (see [Secret inventory](secret-inventory.md)).
  2. Credentials that can't be revoked (Talos PKI, the age key itself) are only useful from inside the network,
     so **network reachability is the real control** for them.
  3. Nothing is reachable from the internet except through Cloudflare, ideally only after a login at Cloudflare's edge.
- `${SECRET_DOMAIN}` is encrypted, but that is obscurity, not protection. The domain appears in Certificate Transparency logs and public DNS.

The attackers that matter:

| Attacker | Gets in through | Limited by |
|----------|-----------------|------------|
| Internet scanner / bot | A public hostname | Cloudflare tunnel only, edge login, patching |
| Supply chain | A compromised image or chart that Renovate merges | Pinned versions, review of risky updates, in-cluster isolation |
| Someone who gets the age key | Decrypts the whole repo, history included | Scoped, revocable tokens. Unrevocable keys only usable from the LAN |
| Compromised device on the home network | The LAN | Network segmentation (see [LAN and VLANs](../networking/lan.md)) |
| Someone with push access to `main` | Flux applies whatever lands there | GitHub account security and branch protection |

# Exposure by design (Talos cluster)

## Internet

Public traffic arrives only through the **cluster's Cloudflare tunnel**, which forwards `*.${SECRET_DOMAIN}` to
**`envoy-external` only**, with a catch-all `http_status:404` ([config](../../kubernetes/apps/network/cloudflare-tunnel/app/helmrelease.yaml)).
An app is public only if its `HTTPRoute` attaches to `envoy-external`. The public apps are listed in [Ingress and DNS](../networking/ingress-and-dns.md).
The Flux webhook is one of them; it checks GitHub's HMAC signature, and a forged call can only trigger a reconcile.

Compose stacks outside Kubernetes have their own Cloudflare tunnel (see [Compose stacks](../apps/compose-stacks.md)). The same
principles apply to it.

Properties that hold, checked in config:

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
| Omni, Dex for Omni, Docker hosts | Admin devices only |

# Findings from config (2026-12 review)

Each of these can be read from the repo. Whether the live system is affected in practice (for example, whether a port is
actually forwarded) is tracked privately.

| # | Finding | Fix |
|---|---------|-----|
| 1 | **One age key decrypts everything, and it's loaded into the Talos cluster** (`flux-system/sops-age`). Reading that Secret also decrypts the Talos PKI (`talos/talsecret.sops.yaml`) and the Terraform secrets (`*.enc.yaml`: Proxmox token, cloud-init user) | Split the age key (see [Secrets](../gitops/secrets.md)), then rotate what the old key protected |
| 2 | **Authentik is attached to `envoy-external`**, so its whole surface faces the internet, admin interface included | Edge login, or move it internal (see [Identity](identity.md)) |
| 3 | **`envoy-external`'s HTTPS listener accepts routes from every namespace.** With the wildcard tunnel and external-dns, one `parentRefs` line makes an app public | `allowedRoutes.namespaces.from: Selector` with a label such as `exposure: public` |
| 4 | **No NetworkPolicies in either cluster.** A compromised public pod can reach every database, internal app and the kube API | Default-deny where apps are public, and block pod egress to the management plane |
| 5 | **The Compose stacks' tunnel** ([`stacks/cloudflared`](../../stacks/cloudflared/docker-compose.yml)) is token-based: its routes live in the Cloudflare dashboard, not git, and it runs with `network_mode: host`, so it can reach anything its host can | Keep its routes in git with a catch-all 404, or merge the tunnels |
| 6 | **Omni's config advertises SideroLink on `${HOST_PUBLIC_IP}:50180`**, which only works with an inbound port forward. That would conflict with "nothing exposed directly" | Reach Omni over the LAN or a VPN only, or retire it with the talhelper decision |
| 7 | **The Omni Dex config** ([`stacks/omni/dex.yaml`](../../stacks/omni/dex.yaml)) has a placeholder client secret and a personal email address in plaintext | Move both to environment variables, and change the client secret |
| 8 | **The Traefik dashboard** has an `IngressRoute` with no auth middleware (LAN only) | Add the `authentik` middleware, or disable it. It goes away when Traefik is retired |
| 9 | **The Traefik Cloudflare secret holds `CF_API_EMAIL` next to the token.** A scoped token doesn't need the email; the account-wide Global API Key does | Use a scoped token only (see [Secret inventory](secret-inventory.md)) |
| 10 | **The Gitea runner token is instance-level** (per its commit history), so a leaked token can register a runner for every repo | Register at org or repo level |
| 11 | **Push to `main` is cluster-admin.** Flux applies whatever lands there, and Renovate can merge minor and patch updates | Branch protection, hardware-key 2FA. Optionally, manual merges for public-facing apps |
| 12 | `.sops.yaml` sets `mac_only_encrypted: true`, so names, namespaces and kinds aren't covered by the MAC | Accepted: changing them needs push access, which is already game over |

# Hardening plan

These are design choices that follow from the findings above.

| Change | Why | Where |
|--------|-----|-------|
| Cloudflare Access (social login) in front of public hostnames | Unauthenticated requests never reach the origin, so an app's CVE isn't reachable from the internet | [Identity](identity.md) |
| Split the age key so no cluster can decrypt the Talos PKI or Terraform secrets | Reading `flux-system/sops-age` shouldn't unlock the hypervisor | [Secrets](../gitops/secrets.md) |
| Allow only labelled namespaces on `envoy-external` (`allowedRoutes.namespaces.from: Selector`) | Making an app public should need two deliberate changes, not one `parentRefs` line | [Ingress and DNS](../networking/ingress-and-dns.md) |
| Default-deny NetworkPolicies where apps are public, and block pod egress to the management plane | Contain a compromised public app | [Cilium](../networking/cilium.md) |
| Keep every tunnel's routes in git, with a catch-all 404 | Review the public surface in PRs | [Compose stacks](../apps/compose-stacks.md) |
| Branch protection on `main`, and hardware-key 2FA on GitHub | Push access to `main` is cluster-admin | [Flux](../gitops/flux.md) |

# Decisions

## Public apps only through Cloudflare, ideally with an edge login

- **Decided:** 2026-12-02 (goal stated by owner) · **Confidence:** confirmed · **Status:** partly in place

**Why:** Hosting apps for family rules out a VPN (see [Ingress and DNS](../networking/ingress-and-dns.md)).
Cloudflare's tunnel already avoids open ports. Adding **Cloudflare Access** with social login (Google/GitHub) means
an unauthenticated request never reaches the origin. Access is free for up to 50 users.

**Exceptions:** The Flux webhook can't log in. It stays HMAC-protected, with an Access bypass for that one hostname.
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
actual token scopes and permissions, firewall and inter-VLAN rules, device models and firmware, where key backups are kept,
and confirmed exploitability. These go in **draft GitHub security advisories** on this repo, which stay private
unless published (never publish them). When a gap is fixed, close the advisory and document the resulting control here.
