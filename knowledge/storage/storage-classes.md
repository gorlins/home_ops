---
type: Platform Component
title: Storage classes
description: The three storage classes on the Talos cluster (ceph-rbd from Proxmox Ceph, Longhorn, local-path), and which workloads go on which.
tags: [storage, ceph, rook, longhorn]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: rook-ceph-pve
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/rook-ceph-pve/rook-ceph-pve/helmrelease.yaml
  - id: longhorn
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/longhorn-system/longhorn/helmrelease.yaml
  - id: local-path
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/local-path-storage/local-path-storage/helmrelease.yaml
  - id: notes
    resource: https://github.com/gorlins/home_ops/blob/main/NOTES.md
---

# Current state

| Class | Backend | Use for | Examples |
|-------|---------|---------|----------|
| `ceph-rbd` | Proxmox's Ceph cluster, consumed by **Rook in external mode** (`rook-ceph-pve`) | Large data that must survive losing a VM | Immich library |
| `longhorn` | Longhorn on worker disks, backups to B2 | Small replicated app state | gitea-runner `/data` |
| `local-path` | `/var/mnt/data` on each worker | Data that the app replicates itself | CloudNativePG Postgres |

To move a PVC between classes, use `korb` (see [`NOTES.md`](https://github.com/gorlins/home_ops/blob/main/NOTES.md)).

# Decisions

## Use the hypervisor's Ceph instead of running Ceph in the cluster

- **Confidence:** inferred

**Why:** Running Ceph in VMs that sit on Ceph doubles replication and is fragile. Consuming the
Proxmox cluster's Ceph directly avoids both problems.

**Previously:** Rook ran a Ceph cluster inside Kubernetes (`archived/rook-ceph`, `scripts/purge_ceph.sh`).

**Trade-offs:** The Talos cluster's bulk storage depends on Proxmox.

## Put databases on local-path, not replicated storage

- **Confidence:** inferred

**Why:** CloudNativePG already keeps 3 replicas. Replicated block storage underneath would
waste space and I/O.

**Trade-offs:** local-path volumes are tied to a node. If a worker is lost, CloudNativePG has to rebuild
that replica (see "Check and fix a cnpg cluster" in [`NOTES.md`](https://github.com/gorlins/home_ops/blob/main/NOTES.md)).

## Keep Longhorn for small replicated volumes

- **Confidence:** inferred

**Why:** Built-in backups to B2 and per-volume replication, with no dependency on Proxmox.

**Trade-offs:** It's a third storage system to run and upgrade. Whether it's still worth it is an
[open question](../open-questions.md). The k3s cluster uses Longhorn as well.
