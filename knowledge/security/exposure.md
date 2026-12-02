---
type: Threat Model
title: External exposure and threat model
description: What is reachable from the internet, the LAN and the management plane, the security principles for each, and the findings of the December 2026 review.
tags: [security, exposure, threat-model, cloudflare, network]
status: draft
generated: { by: "process:claude-code", at: "2026-12-02T18:00:00Z" }
sources:
  - id: envoy
    resource: ../../kubernetes/apps/network/envoy-gateway/app/envoy.yaml
  - id: tunnel
    resource: ../../kubernetes/apps/network/cloudflare-tunnel/app/helmrelease.yaml
  - id: external-dns
    resource: ../../kubernetes/apps/network/cloudflare-dns/app/helmrelease.yaml
  - id: flux-receiver
    resource: ../../kubernetes/apps/flux-system/flux-instance/app/receiver.yaml
  - id: authentik
    resource: ../../kubernetes/apps/authentik/authentik/helmrelease.yaml
  - id: immich
    resource: ../../kubernetes/apps/immich/immich/helmrelease.yaml
  - id: traefik
    resource: ../../kubernetes/apps/traefik/traefik/app/helmrelease.yaml
  - id: docker-tunnel
    resource: ../../stacks/cloudflared/docker-compose.yml
  - id: omni
    resource: ../../stacks/omni
  - id: workflows
    resource: ../../.github/workflows
---

# Threat model

This repo is **public**. That shapes everything else:

- Anyone can read the full config and history, including every SOPS ciphertext. Git history is permanent:
  rotating the age key does not make old ciphertext unreadable to someone who later gets the old key.
- So the plan is to **assume the age key might leak one day** and keep the damage small:
  1. Committed credentials are revocable, narrowly scoped app tokens (see [Secret inventory](secret-inventory.md)).
  2. Credentials that can't be revoked (Talos PKI, the age key itself) are only useful from inside the network,
     so **network reachability is the real control** for them.
  3. Nothing is reachable from the internet except through Cloudflare, and ideally only after a login at Cloudflare's edge.
- `${SECRET_DOMAIN}` is encrypted, but that is obscurity, not protection. The domain appears in Certificate Transparency logs and public DNS.

The attackers that matter, roughly in order of likelihood:

| Attacker | Gets in through | Worst outcome |
|----------|-----------------|---------------|
| Internet scanner / bot | A public hostname (Immich, Authentik login, Flux webhook) or a forwarded port | Exploit a public app's CVE, then move sideways in the cluster |
| Supply chain | A compromised image or chart that Renovate auto-merges | Code running in the cluster with that app's access |
| Someone who gets the age key (laptop, LastPass, in-cluster `flux-system/sops-age`) | Decrypts the whole repo, history included | Every credential in [Secret inventory](secret-inventory.md) |
| Compromised LAN device (IoT, guest, a family laptop) | Same network as the nodes, if the network is flat | Talos API, Kubernetes API, Proxmox UI, Ceph, all internal apps |

# Exposure today

## Internet (through Cloudflare)

| Path | Reaches | Auth in front |
|------|---------|---------------|
| Cluster tunnel `cloudflare-tunnel` | `*.${SECRET_DOMAIN}` → **`envoy-external` only**, with a catch-all `http_status:404` ([config](../../kubernetes/apps/network/cloudflare-tunnel/app/helmrelease.yaml)) | None at the edge |
| ↳ `immich.` | Immich | Immich's own login (password, or OAuth if configured in the Immich UI; not in git) |
| ↳ `authentik.` | Authentik: login flows, **admin UI** and API | Authentik itself |
| ↳ `flux-webhook.` | Flux `Receiver` | GitHub HMAC signature ([receiver](../../kubernetes/apps/flux-system/flux-instance/app/receiver.yaml)). Worst case, a forged call only triggers a reconcile |
| Docker-host tunnel ([`stacks/cloudflared`](../../stacks/cloudflared/docker-compose.yml)) | **Not in git.** Token-mode tunnel whose hostname rules live in the Cloudflare dashboard. It runs with `network_mode: host`, so it can reach anything the Docker host can reach | Unknown. See questions |
| Omni SideroLink ([`stacks/omni`](../../stacks/omni/compose.yaml)) | Advertises WireGuard on `${HOST_PUBLIC_IP}:50180`, which suggests an **inbound port forward**, against the "nothing exposed directly" rule | WireGuard keys |

What already holds up (checked in this review):

- The cluster tunnel can only reach `envoy-external`. Apps attached only to `envoy-internal` can't be reached from the internet,
  even if someone guesses their hostname.
- external-dns only publishes routes on `envoy-external` (`--gateway-name=envoy-external`), so internal hostnames and private IPs stay out of public DNS.
- Every version of every `*.sops.yaml` / `*.enc.yaml` in git history is encrypted (each carries a SOPS MAC). No plaintext secret was ever committed.
  `kubeconfig`, `talosconfig` and `age.key` are gitignored.
- GitHub Actions use read-only or narrow permissions. The only `pull_request_target` workflow (labeler) doesn't check out PR code.
- cloudflared runs as non-root with a read-only root filesystem and all capabilities dropped.

## LAN

Everything else is internal: Grafana, Gitea, Gatus, Longhorn UI (Traefik + Authentik forward auth), Traefik dashboard
(**no auth middleware**), Authentik LDAP (389, and 636 with TLS), k8s-gateway DNS. LoadBalancer IPs come from 10.10.10.0/24
(Talos: the whole /24; k3s: .160/27). See [LAN and VLANs](../networking/lan.md) for what "LAN" actually means here.

## Management plane

| Interface | Where | Who should reach it |
|-----------|-------|---------------------|
| Proxmox UI / API (:8006) | `pve-*` hosts | Admin devices only |
| Talos API (:50000), Kubernetes API (10.10.10.8:6443, 10.10.10.88:6443) | Nodes, VIPs | Admin devices only. Holding the Talos PKI is not enough without network access |
| Ceph (mgr :9283, monitors) | 10.10.10.63/.64/.72, 10.10.11.0/24 | Nodes and monitoring only |
| Omni (:443, :8090, :8100) and Dex (:5556) | Docker host | Admin devices only |
| Docker hosts (Komodo, NAS `alexandria`) | `cluster` bridge (the NAS also has a NIC on `home`) | Admin devices only |

Whether this holds depends on segmentation that isn't in the repo. See questions.

# Findings

Severity is for a homelab with family users. "Verify" means the answer isn't in git.

| # | Severity | Finding | Recommendation |
|---|----------|---------|----------------|
| 1 | High | **One age key decrypts everything, and it lives in the cluster** (`flux-system/sops-age`). Reading that one Secret (a stolen ServiceAccount token, an etcd backup, a node compromise) gives the Talos PKI, the Proxmox API token and the cloud-init password as well as every app token. A cluster compromise becomes a hypervisor compromise. | Split keys: a second age recipient for `talos/` and `*.enc.yaml` that is **never** loaded into a cluster. See [Secrets](../gitops/secrets.md). Rotate the underlying credentials afterwards, since the old ciphertext stays in history |
| 2 | High | **Authentik is fully public**, admin UI and API included. It is the most valuable target (it gates every app) and has a large surface. | Put an edge login (Cloudflare Access) in front, or move Authentik inside and expose a smaller broker. See [Identity](identity.md) |
| 3 | High (verify) | **The Docker-host tunnel's routes aren't in git** and it runs on the host network. A stale dashboard rule could publish Nextcloud's AIO admin (:8080), Proxmox, or anything else on the LAN. | List its public hostnames. Move the rules to git (a config file like the cluster tunnel, or Terraform's Cloudflare provider) with a catch-all 404. Consider merging the tunnels (already an open question) |
| 4 | Medium-High (verify) | **Immich is public with only its own login**, and it's a large, fast-moving app. Unclear whether password login is disabled in favour of OAuth. | Cloudflare Access in front, or at least OAuth only, with password login disabled. Check how the mobile app copes with Access (service token or custom headers) |
| 5 | Medium (verify) | **Omni advertises SideroLink on the public IP** (UDP 50180). Omni has admin over every machine it manages. Its Dex config has a placeholder client secret (`omni-dex-secret`) and a personal email address in plaintext. | Confirm whether the port forward exists. If Omni stays, keep it reachable only from the LAN or over a VPN. Move the client secret and email out of the public file |
| 6 | Medium | **Any namespace can attach to the public gateway** (`envoy-external`'s HTTPS listener has `allowedRoutes: All`). With the wildcard tunnel and external-dns, one wrong `parentRefs` makes an app public within minutes. | Restrict the listener to namespaces carrying a label like `exposure: public` (`from: Selector`). Have CI list the routes on `envoy-external` so a change shows up in PRs |
| 7 | Medium | **No NetworkPolicies in either cluster.** A compromised public pod (Immich, Authentik) can reach every Postgres cluster, every internal app, Flux and the kube API. | Default-deny ingress in the namespaces with public routes, then allow only what's needed (Cilium policies). Block pod egress to the management plane (Proxmox, Talos API, Ceph) |
| 8 | Medium (verify) | **Token scopes aren't recorded.** Cloudflare (five or six tokens), Proxmox and B2 could be anything from tightly scoped to all-powerful. Traefik's `CF_API_EMAIL` hints at a Global API Key. | Fill in the scope column of the [Secret inventory](secret-inventory.md). Cloudflare: zone-scoped `DNS:Edit` tokens, with client-IP filtering to the home IP. Proxmox: a dedicated user with a privilege-separated token. B2: one key per bucket and prefix, without `deleteFiles`, plus Object Lock or a lifecycle rule so a leaked key can't wipe backups |
| 9 | Low | **Traefik dashboard** on the LAN without auth middleware. | Add the `authentik` middleware or disable the dashboard. It goes away anyway if Traefik is retired |
| 10 | Low | Renovate **auto-merges** minor and patch updates, including public apps, straight into the cluster. | Accepted trade-off: fast security patches against supply-chain risk. Optionally, require a manual merge for `authentik`, `cloudflared` and `immich` |
| 11 | Low | `.sops.yaml` sets `mac_only_encrypted: true`, so names, namespaces and kinds aren't covered by the MAC. Someone with push access could change them without breaking decryption. | Acceptable: push access is already game over. Noted so it isn't a surprise |
| 12 | Info | Personal identifiers in plaintext: an email in `stacks/omni/dex.yaml`, and a name in the B2 bucket name. | Move the email to an env var. Optional for the bucket |
| 13 | Medium (verify) | **Push to `main` is cluster-admin.** Flux applies whatever lands on `main`, and Renovate (a GitHub App) can merge there. The GitHub account and its apps are the root of trust for both clusters. | Hardware-key 2FA on the GitHub account. Branch protection or a ruleset on `main` (required checks, no force-push). Review which apps have write access |

# Decisions

## Public apps only through Cloudflare, ideally with an edge login

- **Decided:** 2026-12-02 (goal stated by owner) · **Confidence:** confirmed · **Status:** partly in place

**Why:** Hosting apps for family rules out a VPN (see [Ingress and DNS](../networking/ingress-and-dns.md)).
Cloudflare's tunnel already avoids open ports. Adding **Cloudflare Access** with social login (Google/GitHub) means
an unauthenticated request never reaches the origin, so an unpatched CVE in Immich or Authentik isn't reachable
from the internet. Access is free for up to 50 users.

**Exceptions:** The Flux webhook can't log in. It stays HMAC-protected, with an Access bypass for that one hostname
(optionally limited to GitHub's hook IP ranges). Mobile and API clients (Immich app) need service tokens or a bypass, to verify.

**Trade-offs:** Even more dependence on Cloudflare, and a second login for family members unless the app trusts Cloudflare's identity.

## Management interfaces are never public

- **Decided:** 2026-12-02 (goal stated by owner) · **Confidence:** confirmed

**Why:** Proxmox, Talos, the Kubernetes APIs, Ceph, Omni and Docker hosts give full control of the lab, and the Talos PKI
can't be revoked. Network reachability is the only thing between a leaked age key and the nodes.

**How:** No tunnel route and no port forward reaches them. Ideally they sit on a management VLAN that only admin devices can reach
(see [LAN and VLANs](../networking/lan.md)).
