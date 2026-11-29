---
id: ADR-0007
title: Tiered storage (Proxmox Ceph via Rook, Longhorn, local-path)
status: accepted
date: 2026-11-29
tags: [storage, ceph, longhorn, rook]
confidence: inferred
---

# ADR-0007: Tiered storage

## Context

Workloads have different needs: large media libraries, small app state that
should survive a node loss, and databases that replicate themselves. Proxmox
already runs a Ceph cluster for VM disks.

## Decision

Three storage classes, each for a different job:

| Class | Backend | Use for | Example |
|-------|---------|---------|---------|
| `ceph-rbd` | Proxmox's Ceph, consumed with **Rook in external mode** (`rook-ceph-pve`) | Large data that must survive losing a VM | Immich library |
| `longhorn` | Longhorn on worker disks, backups to B2 | Small replicated app state | gitea-runner `/data` |
| `local-path` | `/var/mnt/data` on each worker | Data that replicates at the app layer | CNPG Postgres |

## Alternatives considered

- **Rook running Ceph inside the cluster**: tried and archived
  (`archived/rook-ceph`, `scripts/purge_ceph.sh`). Ceph-in-VMs-on-Ceph doubles
  replication and is fragile. Using the hypervisor's Ceph directly avoids that. _(inferred)_
- **Longhorn for everything**: replicated storage under a replicated database
  wastes space and I/O; Longhorn is also slower for large media. _(inferred)_
- **NFS from a NAS**: not used. Why not isn't recorded.

## Consequences

- Good: databases get local-disk speed; media sits on the biggest pool.
- Cost: three storage systems to understand and upgrade.
- Risk: `local-path` volumes are tied to a node. Losing a worker means CNPG must
  rebuild that replica (see `NOTES.md` → "Check and fix a cnpg cluster").
- Follow-up: Does Longhorn still earn its place, or can its users move to `ceph-rbd`?
  See [open questions](../open-questions.md).
- Moving PVCs between classes: use `korb` (see `NOTES.md`).
