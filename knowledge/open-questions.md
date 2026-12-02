---
type: Backlog
title: Open questions and loose ends
description: Migrations in progress, decisions still to make, and the few facts worth recording.
tags: [backlog]
generated: { by: "process:claude-code", at: "2026-12-02T18:00:00Z" }
---

# Open questions and loose ends

When one is resolved, record the outcome in the concept it concerns, add a `log.md` entry, and delete the bullet here.
This bundle doesn't try to document everything: only what is worth knowing later.

## Migrations in progress

- [ ] **Converge on `clusters/`.** Move the Talos cluster's apps out of `kubernetes/` into `clusters/<talos-cluster>/`
      plus shared `clusters/infra/`. Re-point its Flux sync path without pruning, and update `flux-local` and Renovate paths.
      ([Flux and repo layout](gitops/flux.md))
- [ ] **Merge the private Ansible repo into this one**, moving its roles and inventory here and its secrets to SOPS. Then the inventory
      has one source of truth. ([Nodes](hardware/nodes.md), [External services](hardware/external-services.md))
- [ ] **Prune what doesn't add value.** Delete `archived/observability/` and other template leftovers that do nothing useful.
      ([Monitoring](observability/monitoring.md))
- [ ] **Replace the template `README.md`** with a short description of this lab that links to `knowledge/`.
- [ ] Empty files at the repo root: `config_rook_external.sh`, `mtest.yaml`.

## Decisions to make

- [ ] **One Gateway API implementation for both clusters that does forward auth.** Forward auth is the only reason Traefik
      still runs on Talos. The candidates are Envoy Gateway (`SecurityPolicy` ext auth), Traefik (k3s default, ForwardAuth
      middleware) and Cilium Gateway (no ext auth). Simplest wins. ([Ingress and DNS](networking/ingress-and-dns.md))
- [ ] **Identity provider.** Keep Authentik, or move to something simpler (Dex, Authelia), possibly with a Samba AD DC
      and social logins. Best decided together with the gateway, since both affect forward auth. ([Identity](security/identity.md))
- [ ] **Replace talhelper (abandoned).** Manage Talos with Omni or Terraform (`talos.tf` and `modules/talos_cluster` already exist),
      or drop Talos for k3s. Whatever is picked decides the fate of `stacks/omni` and the Terraform Talos module.
      ([Talos cluster](clusters/talos-cluster.md))
- [ ] **A cohesive storage plan.** Longhorn lacks bitrot protection and can't span disks. Proxmox-managed Ceph is awkward
      (Ceph dashboard, S3). In-cluster Rook is blocked on a storage network. ([Storage classes](storage/storage-classes.md))
- [ ] **Storage network** (10.10.11.0/24, MTU 9000, the Ceph network): commented out on every Talos worker. It's only useful if
      Rook or Longhorn get a dedicated storage NIC, which needs Multus working with Cilium. ([Cilium](networking/cilium.md))
- [ ] **What the k3s cluster is for.** ([k3s cluster](clusters/k3s-cluster.md))
- [ ] **Gitea vs. self-hosted GitLab** for sensitive repos, given GitLab's better MCP/Claude support. Probably overkill. ([Gitea](apps/gitea.md))
- [ ] **Paperless and Nextcloud AIO in Kubernetes?** Paperless has no official chart. Nextcloud's Helm release lacks AIO features
      such as backup. ([Compose stacks](apps/compose-stacks.md))
- [ ] **One Cloudflare tunnel or two?** Docker apps and the cluster each have their own. Merging them would be simpler, but Docker apps
      would then depend on Kubernetes. ([Compose stacks](apps/compose-stacks.md))
- [ ] **CoreDNS**: the Flux app and the helmfile bootstrap entry are both commented out, so Talos's built-in CoreDNS is in use.
      If that's intended, delete `kubernetes/apps/kube-system/coredns`.
- [ ] **Headlamp in the cluster**: I use Headlamp locally, and couldn't get RBAC working for the in-cluster deployment.
      Is a deployed copy worth it, or should `kubernetes/apps/kube-system/headlamp` go?
- [ ] **Talos disk encryption** with the TPM, and Secure Boot for `talos-opti`. ([Talos cluster](clusters/talos-cluster.md))
- [ ] **`cnpg-system/cluster-example`**: a sample cluster that is still deployed?

## Security review (2026-12)

Findings are in [Exposure and threat model](security/exposure.md). These need facts that aren't in the repo.

**Public surface**
- [ ] **Which hostnames does the Docker-host tunnel** (`stacks/cloudflared`) route, and to what? Is there a catch-all 404?
- [ ] **Are any ports forwarded** on the router? In particular UDP 50180 for Omni SideroLink (`HOST_PUBLIC_IP`), and is UPnP off?
- [ ] **Is Cloudflare Access (Zero Trust) used** on any hostname today? Is Cloudflare's WAF or bot protection on?
- [ ] **Immich login:** password login enabled, or OAuth only? Which clients need it (mobile app, public share links)?
- [ ] **Is Omni still running**, and who can reach :443, :8090, :8100 and Dex's :5556?

**Credential scope** (fill in [Secret inventory](security/secret-inventory.md))
- [ ] **Cloudflare:** is each credential a scoped API token, or is any of them the **Global API Key** (Traefik's `CF_API_EMAIL` suggests so)?
      Which permissions and zones? Are any IP-restricted? Is the same token reused across cert-manager, external-dns, Traefik, Omni and Nextcloud?
- [ ] **Proxmox:** which user is the Terraform token for (`root@pam`?), is privilege separation on, and which roles does it have?
- [ ] **B2:** is the key limited to one bucket, and can it delete files? Is Object Lock or file versioning on?
- [ ] **Cloud-init:** are `ci.keys` public keys only? Is SSH password login disabled on templated VMs?
- [ ] **GitHub:** 2FA type, branch protection or rulesets on `main`, and which apps (Renovate, Claude, ...) have write access?
- [ ] Where else is the age key? Only the laptop, LastPass and the cluster?

**Network** (fill in [LAN and VLANs](networking/lan.md))
- [ ] Router/firewall make and model, and is its config backed up anywhere?
- [ ] **Which VLANs exist** (IDs, subnets), and which are `cluster` and `home` on Proxmox? Is there a separate management, IoT or guest VLAN?
- [ ] **Inter-VLAN rules:** can family, IoT or guest devices reach 10.10.10.0/24, especially Proxmox :8006, Talos :50000 and the APIs on :6443?
- [ ] Where are the Proxmox hosts' own management IPs, and any IPMI/iDRAC?
- [ ] Why is the NAS `alexandria` dual-homed on `cluster` and `home`? Does it route between them?
- [ ] Is 10.10.11.0/24 (Ceph) isolated, i.e. not routed?
- [ ] Does the Talos LoadBalancer pool (the whole /24) overlap with the router's DHCP range?

**Changes to decide** (doc-only review; nothing changed yet)
- [ ] Put Cloudflare Access in front of public hostnames, and/or move Authentik internal. ([Identity](security/identity.md))
- [ ] Split the age key so the cluster can't decrypt the Talos PKI or Terraform secrets. ([Secrets](gitops/secrets.md))
- [ ] Restrict `envoy-external` to labelled namespaces, and add default-deny NetworkPolicies where apps are public.
- [ ] Move the Docker tunnel's routes into git, or merge the two tunnels.
- [ ] Take the email address and placeholder client secret out of `stacks/omni/dex.yaml`.

## Worth recording

- [ ] Date of the last **restore test** for CloudNativePG and Longhorn. ([Postgres](storage/postgres.md))
- [ ] How the **Compose stacks' data is backed up**. ([Compose stacks](apps/compose-stacks.md))
- [ ] Where **alerts** go (Alertmanager receiver, Gatus notifications), and what ships logs to Loki. ([Monitoring](observability/monitoring.md))
