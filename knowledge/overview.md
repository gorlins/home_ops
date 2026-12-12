---
type: Overview
title: System overview
description: The layers of the homelab, how a change reaches a cluster, how requests flow, and where data lives.
tags: [overview, architecture]
generated: { by: "process:claude-code", at: "2026-12-12T05:22:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
sources:
  - id: talconfig
    resource: ../talos/talconfig.yaml
  - id: flux-cluster
    resource: ../kubernetes/flux/cluster/ks.yaml
---

# Layers

| Layer | What runs there | Details |
|-------|-----------------|---------|
| Apps | Immich, Gitea + Actions runner, Authentik, Grafana, ... | [Gitea](apps/gitea.md), [Identity](security/identity.md) |
| Platform | Flux, Cilium, Envoy Gateway, cert-manager, CloudNativePG, Rook (external Ceph), Longhorn, local-path, SOPS | [GitOps](gitops/flux.md), [Networking](networking/ingress-and-dns.md), [Storage](storage/storage-classes.md) |
| Kubernetes | **Talos cluster** `kubernetes` (3 control planes + 4 workers, VIP 10.10.10.8). **k3s cluster** on MicroOS (in progress, VIP 10.10.10.88) | [Talos cluster](clusters/talos-cluster.md), [k3s cluster](clusters/k3s-cluster.md) |
| Virtualisation | Proxmox VE cluster (`pve-*`) with hyper-converged Ceph. VM templates built by Terraform | [Proxmox](hardware/proxmox.md) |
| Hardware | Proxmox hosts, a bare-metal Dell Optiplex (`talos-opti`), a Mac mini (`mini`). Network 10.10.10.0/24 | [Nodes](hardware/nodes.md) |

Outside Kubernetes: Docker Compose stacks (Omni + Dex, Nextcloud AIO, Paperless,
cloudflared; see [Compose stacks](apps/compose-stacks.md)) and Backblaze B2 for
off-site backups (see [External services](hardware/external-services.md)).

# How a change reaches the Talos cluster

1. Edit YAML under `kubernetes/apps/<namespace>/<app>/` and push to `main`.
2. A GitHub webhook pokes the Flux receiver, which is exposed on `envoy-external`.
3. Flux reconciles `cluster-apps`, which creates one Flux Kustomization per app. It decrypts `*.sops.yaml` with the
   in-cluster `flux-system/sops-age` key.
4. Renovate opens PRs, or auto-merges minor and patch updates. The `flux-local` workflow diffs HelmReleases on PRs.

Talos node config is **not** reconciled by Flux. It is generated locally by
talhelper and applied with `talosctl` (see [Talos cluster](clusters/talos-cluster.md)).

The k3s cluster reconciles `./clusters/k3s` instead. See [Flux and repo layout](gitops/flux.md).

# Request flow (Talos cluster)

| Client | Path |
|--------|------|
| Internet | Cloudflare → cloudflared tunnel → `envoy-external` → HTTPRoute → Service |
| LAN | Home DNS forwards `${SECRET_DOMAIN}` → k8s-gateway → `envoy-internal` → HTTPRoute → Service |

Details in [Ingress and DNS](networking/ingress-and-dns.md).

# Where data lives

| Data | Storage | Protection |
|------|---------|------------|
| Postgres (Immich, Gitea, Authentik) | CloudNativePG on `local-path` (worker data disk) | 3 replicas + barman-cloud backups to B2, 30 days |
| Immich library | `ceph-rbd` from Proxmox Ceph | Ceph replication |
| Gitea runner state, small app PVCs | Longhorn | Longhorn replicas + Longhorn backups to B2 |
| Cluster intent | This git repo | GitHub; secrets encrypted with age |

Details in [Storage classes](storage/storage-classes.md) and [Postgres](storage/postgres.md).
