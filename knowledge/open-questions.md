---
type: Backlog
title: Open questions and loose ends
description: Migrations in progress, decisions still to make, and facts not yet written down.
tags: [backlog]
generated: { by: "process:claude-code", at: "2026-11-30T01:45:00Z" }
---

# Open questions and loose ends

When one is resolved, record the outcome in the concept it concerns, add a `log.md` entry, and delete the bullet here.

## Migrations in progress

- [ ] **Converge on `clusters/`.** Move the Talos cluster's apps out of `kubernetes/` into `clusters/<talos-cluster>/`
      plus shared `clusters/infra/`. Re-point its Flux sync path without pruning, and update `flux-local` and Renovate paths.
      ([Flux and repo layout](gitops/flux.md))
- [ ] **Ingress stack per cluster.** The Talos cluster uses Envoy Gateway; the k3s cluster uses Cilium Gateway API.
      Pick one for the shared `clusters/infra/`. ([Ingress and DNS](networking/ingress-and-dns.md))
- [ ] **Retire Traefik.** It still serves the Longhorn UI Ingress and the Authentik forward-auth middleware. Move both to Envoy Gateway
      (`HTTPRoute` + `SecurityPolicy`). ([Identity](security/identity.md))
- [ ] **Merge the private Ansible repo into this one**, moving its roles and inventory here and its secrets to SOPS. Then the inventory
      has one source of truth. ([Nodes](hardware/nodes.md), [External services](hardware/external-services.md))
- [ ] **Replace the template `README.md`** with a short description of this lab that links to `knowledge/`.
- [ ] Empty files at the repo root: `config_rook_external.sh`, `mtest.yaml`.

## Decisions to make

- [ ] **Replace talhelper (abandoned).** Manage Talos with Omni or Terraform (`talos.tf` and `modules/talos_cluster` already exist),
      or drop Talos for k3s. Whatever is picked decides the fate of `stacks/omni` and the Terraform Talos module.
      ([Talos cluster](clusters/talos-cluster.md))
- [ ] **What the k3s cluster is for.** ([k3s cluster](clusters/k3s-cluster.md))
- [ ] **Gitea vs. self-hosted GitLab** for sensitive repos, given GitLab's better MCP/Claude support. Probably overkill. ([Gitea](apps/gitea.md))
- [ ] **Paperless and Nextcloud AIO in Kubernetes?** Paperless has no official chart. Nextcloud's Helm release lacks AIO features
      such as backup. ([Compose stacks](apps/compose-stacks.md))
- [ ] **One Cloudflare tunnel or two?** Docker apps and the cluster each have their own. Merging them would be simpler, but Docker apps
      would then depend on Kubernetes. ([Compose stacks](apps/compose-stacks.md))
- [ ] **CoreDNS**: the Flux app and the helmfile bootstrap entry are both commented out, so Talos's built-in CoreDNS is in use.
      If that's intended, delete `kubernetes/apps/kube-system/coredns` and record why.
- [ ] **Longhorn vs. ceph-rbd** on the Talos cluster. ([Storage classes](storage/storage-classes.md))
- [ ] **Storage network** (10.10.11.0/24, MTU 9000): commented out on every Talos worker. Adopt it or delete it. ([Nodes](hardware/nodes.md))
- [ ] **Talos disk encryption** with the TPM, and Secure Boot for `talos-opti`. ([Talos cluster](clusters/talos-cluster.md))
- [ ] **Headlamp**: disabled. Keep or delete?
- [ ] **`cnpg-system/cluster-example`**: a sample cluster that is still deployed?

## Not written down yet

- [ ] Date of the last **restore test** for CloudNativePG and Longhorn. ([Postgres](storage/postgres.md))
- [ ] Physical hardware: Proxmox host models, CPU/RAM, disks, UPS, switch, router. ([Proxmox](hardware/proxmox.md))
- [ ] Which host runs each Compose stack, and how its data is backed up. ([Compose stacks](apps/compose-stacks.md))
- [ ] Where alerts go (Alertmanager receiver, Gatus notifications), and what ships logs to Loki. ([Monitoring](observability/monitoring.md))
- [ ] Remote access for internal-only apps (VPN? none?).
