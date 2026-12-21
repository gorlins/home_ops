---
type: Platform Component
title: Storage classes
description: The storage classes on the Talos cluster (ceph-rbd from Proxmox Ceph, Longhorn, local-path), the principles for choosing between them, and the known gaps.
tags: [storage, ceph, rook, longhorn]
generated: { by: "process:claude-code", at: "2026-12-21T15:40:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T15:27:00Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-14T22:41:48Z", x-home-ops-via: pr }
sources:
  - id: rook-ceph-pve
    resource: ../../kubernetes/apps/rook-ceph-pve/rook-ceph-pve/helmrelease.yaml
  - id: rook-ceph-operator
    resource: ../../kubernetes/apps/rook-ceph/rook-ceph/helmrelease.yaml
  - id: ceph-csi-drivers
    resource: ../../kubernetes/apps/rook-ceph/ceph-csi-drivers/image-set.yaml
  - id: longhorn
    resource: ../../kubernetes/apps/longhorn-system/longhorn/helmrelease.yaml
  - id: longhorn-jobs
    resource: ../../kubernetes/apps/longhorn-system/longhorn/jobs.yaml
  - id: local-path
    resource: ../../kubernetes/apps/local-path-storage/local-path-storage/helmrelease.yaml
  - id: immich-pvc
    resource: ../../kubernetes/apps/immich/immich/pvc.yaml
  - id: notes
    resource: ../../NOTES.md
---

# Principles

- **Kubernetes should mostly use in-cluster storage.** The cluster shouldn't depend on Proxmox Ceph
  for data it can hold itself, especially data that can be rebuilt (e.g. Prometheus).
- **Large or important files go on Ceph.** Ceph on Proxmox mainly holds Proxmox VM drives. CephFS holds
  important file storage (Paperless, Nextcloud, the NAS shares), especially large data; how it's divided is in [CephFS layout](cephfs.md).
- **Apps that replicate themselves get plain local disk.**

Which workload goes where on `prod`, and how each gets an off-site copy, is in
[Ceph for critical data, Longhorn for cluster-local data](../decisions/2026-12-21-storage-split-ceph-critical-longhorn-local.md).

# Current state

| Class | Backend | Use for | Examples |
|-------|---------|---------|----------|
| `longhorn` | Longhorn on worker disks, opt-in backups to B2 | In-cluster state, especially data that can be rebuilt | gitea-runner `/data` |
| `local-path` | `/var/mnt/data` on each worker | Apps that replicate their own data | CloudNativePG Postgres |
| `ceph-rbd` | Proxmox's Ceph cluster, consumed by **Rook in external mode** (`rook-ceph-pve`) | Large or important data | Immich library |

**Longhorn backups are opt-in.** Every volume gets daily and monthly local snapshots (the `default` recurring-job
group). Only volumes whose PVC opts into the `backup` group are backed up to B2; the monthly system backup holds
Longhorn's own resources but no volume data. How to opt a volume in is in
[`jobs.yaml`](../../kubernetes/apps/longhorn-system/longhorn/jobs.yaml).

The Talos VMs' own disks are on **local Proxmox storage**, not on Ceph. Only PVs using `ceph-rbd` touch Ceph.

`ceph-csi-drivers` pins the Ceph CSI image to **v3.17.x** (see Decisions).
`rook-ceph-pve` pins the Ceph image to Proxmox's release, **Tentacle v20.2.x** (see Decisions).

To move a PVC between classes, use `korb` (see [`NOTES.md`](../../NOTES.md)).

## Known gaps

- **Longhorn's bitrot protection is weaker than Ceph's.** `snapshotDataIntegrity: enabled` hashes snapshots and rebuilds a
  corrupt replica, but data written since the last snapshot isn't checked, and nothing matches Ceph's deep scrub. That makes me
  less comfortable trusting it with important data.
- **A Longhorn volume can't be bigger than one disk.** Ceph can spread a volume across disks.
- **Proxmox-managed Ceph is awkward**: it doesn't work well with the Ceph dashboard, and Proxmox has no tooling for S3 (RGW).
  The `pve_ceph` Ansible role sets RGW up itself (see [Proxmox](../hardware/proxmox.md)).

# Decisions

- [Ceph for critical data, Longhorn for cluster-local data](../decisions/2026-12-21-storage-split-ceph-critical-longhorn-local.md) (2026-12-21)
- [Longhorn backs up only volumes that opt in](../decisions/2026-12-14-longhorn-backups-opt-in.md) (2026-12-14)

## Use the hypervisor's Ceph instead of running Ceph in the cluster

- **Confidence:** confirmed

**Why:** In-cluster Rook didn't work out on Talos:
- I couldn't get Multus working with Cilium, and didn't want Ceph on a single network without a dedicated storage network.
- There were no spare disks. The only candidate was the 500 GB NVMe passed through by PCI to the Talos VMs.

**Previously:** Rook ran a Ceph cluster inside Kubernetes (`archived/rook-ceph`, `scripts/purge_ceph.sh`).

**Trade-offs:** Large data on the Talos cluster depends on Proxmox. I'd reconsider in-cluster Rook if it turns out to be the right design
and the storage network problem can be solved (see [Cilium](../networking/cilium.md)).

## Pin Ceph CSI below v3.18 until every Proxmox host is x86-64-v3

- **Decided:** 2026-11-30 · **Confidence:** confirmed

**Why:** From v3.18 the `quay.io/cephcsi/cephcsi` image is built on Rocky Linux 10, whose glibc refuses to start
on CPUs below x86-64-v3 (`Fatal glibc error: CPU does not support x86-64-v3`). The Talos VMs use `cpu_type = "host"`,
and not every Proxmox host is v3 (the `racks_v3` HA rule in [`proxmox.tf`](../../proxmox.tf) exists for the same reason),
so the CSI pods crashed. v3.17.x is still built on `quay.io/ceph/ceph:v20` (EL9). The rbd and cephfs drivers each point
`imageSet` at a ConfigMap of their own (`ceph-csi-drivers/image-set.yaml`). The tag is `CEPHCSI_TAG` in that app's
`ks.yaml`, and Renovate is capped at `<3.18.0` for that image. The ConfigMap's name includes the tag, because the
ceph-csi-operator doesn't watch image-set ConfigMaps. A new name changes the Driver specs, so the pods roll.

**Previously:** The tag was set in the Rook operator chart (`csi.cephcsi`), as Rook's docs describe. It never took effect.
Rook v1.21 blanks `rook-csi-operator-image-set-configmap` whenever its plugin image starts with
`quay.io/cephcsi/cephcsi:v3.17`, treating it as a stale v1.20 default.

**Alternatives:** Pin the Talos VMs to v3 hosts with an HA rule, at the cost of losing a node's worth of placement.

**Trade-offs:** The CSI driver will fall behind the version Rook ships. Revisit when Rook stops supporting
v3.17 or all hosts are v3.

## Keep Rook's Ceph image on the Proxmox Ceph release

- **Decided:** 2026-12-01 · **Confidence:** confirmed

**Why:** Rook here only connects to Proxmox's Ceph (external mode). Its Ceph client should match the release
Proxmox runs, Tentacle (v20.2), not whatever the Rook chart ships next. `cephImage.tag` is set in
`rook-ceph-pve` with a `# renovate:` annotation. The Grafana Ceph dashboards are fetched at the same release
(`CEPH_TAG` in [`grafana/ks.yaml`](../../kubernetes/apps/observability/grafana/ks.yaml)). Renovate only offers `v20.2.x`
patches for both `quay.io/ceph/ceph` and `ceph/ceph`.

**Trade-offs:** Upgrading Proxmox's Ceph to a new release means raising this cap by hand.

## Put databases on local-path, not replicated storage

- **Confidence:** confirmed

**Why:** CloudNativePG already keeps 3 replicas. Replicated block storage underneath would
waste space and I/O.

**Trade-offs:** Being tied to a node is how this works, not a side effect. The real cost is recovery: if a worker is lost,
the CloudNativePG instance on it can't move until its PVC is deleted by hand. CloudNativePG then re-clones it from the
primary, which takes longer as the database grows (see "Check and fix a cnpg cluster" in [`NOTES.md`](../../NOTES.md)).

**Alternatives:** Topology-aware, single-replica Longhorn (e.g. `dataLocality: strict-local`) gives the same
node-local layout plus Longhorn snapshots and tooling. It's an option if needed, but local-path is simpler.

## Keep Longhorn for in-cluster replicated volumes

- **Confidence:** confirmed

**Why:** Built-in backups to B2 and per-volume replication, with no dependency on Proxmox. It suits
data that can be rebuilt, rather than relying on external Ceph. The k3s cluster uses Longhorn as well.

**Trade-offs:** No bitrot protection, and volumes are limited to one disk (see Known gaps).
