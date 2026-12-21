---
type: Decision
title: "Proposed: Ceph for critical data, Longhorn for cluster-local data"
description: "Draft: prod keeps Kubernetes off Proxmox Ceph except for critical or large data; Longhorn on each worker's NVMe and bare-metal disks is the default class; open choices per workload (Gitea, CloudNativePG, Immich, observability, off-site copies)."
tags: [decision, storage, ceph, longhorn, backup]
status: draft
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T13:55:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T15:27:00Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../storage/storage-classes.md
  - id: platform
    resource: 2026-12-13-kubernetes-platform-and-hardware.md
  - id: longhorn
    resource: ../../kubernetes/apps/longhorn-system/longhorn/helmrelease.yaml
  - id: longhorn-jobs
    resource: ../../kubernetes/apps/longhorn-system/longhorn/jobs.yaml
  - id: longhorn-integrity
    resource: https://longhorn.io/docs/1.5.3/advanced-resources/snapshot-data-integrity-check
    title: Longhorn snapshot data integrity check
---

# Context and problem

The Talos cluster has three storage classes ([Storage classes](../storage/storage-classes.md)): `longhorn` (the
default class, so anything that names none lands there), `local-path` for CloudNativePG, and `ceph-rbd` from Proxmox's
Ceph for the Immich library. The principles there ("mostly in-cluster storage; large or important files on Ceph") were
never turned into a plan, and the open question "a cohesive storage plan" has stayed open. `prod` is about to be built
fresh ([platform draft](2026-12-13-kubernetes-platform-and-hardware.md)), so where each kind of data lives should be
settled before it is.

What the repo shows today:

- **Prometheus, Loki and Gitea's repositories** name no class, so they are on Longhorn. None of their PVCs opts into the
  `backup` group, so **Gitea's repositories have no copy off the cluster** ([opt-in backups](2026-12-14-longhorn-backups-opt-in.md)).
  Gitea's database is on CloudNativePG, with barman-cloud backups to B2.
- **Immich's library** is on `ceph-rbd`. Nothing in the repo copies RBD volumes off site.
- **Longhorn's bitrot gap is narrower than recorded.** `snapshotDataIntegrity: enabled` hashes snapshot files and
  periodically checks them; a corrupt replica is rebuilt from a healthy one. The live head (data written since the last
  snapshot) isn't covered, and there is no equivalent of Ceph's deep scrub of every object.

The owner's direction (2026-12-21): keep Longhorn to break dependencies between Kubernetes and Ceph. Ceph holds the
super-critical data. Longhorn, on the NVMe drives where possible and on the bare-metal machines' local disks, holds
cluster-local data, especially data that can be rebuilt (Prometheus and the like). Cut cross-system dependencies
wherever possible. Gitea is the uncertain case: Longhorn with Longhorn backups to B2, or Ceph.

# Decision drivers

- **Few cross-system dependencies.** A Ceph outage or maintenance shouldn't stop the cluster's own services.
- **Critical data gets Ceph's guarantees**: scrubbing, replicas spread across hosts, volumes larger than one disk.
- **Everything that can't be rebuilt has an off-site copy**, made by the tool closest to the data.
- Judge on the ideal end state; stay close to upstream defaults.

# Considered options

1. **Split by criticality (proposed).** Longhorn is the default for cluster-local data; Ceph only for critical or large
   data; `local-path` (or Longhorn strict-local) for apps that replicate themselves.
2. **Everything on Ceph RBD.** One storage system and its scrubbing for everything, but every PVC depends on Proxmox
   Ceph, and Ceph already runs near full (three OSDs nearfull).
3. **Everything in-cluster (Longhorn only).** No dependency on Ceph, but large libraries can't span disks and the
   critical data loses deep scrubbing.

# Outcome

Proposed: option 1. Option 2 couples the cluster to Ceph for data that doesn't need it and spends scarce Ceph capacity
on data that can be rebuilt. Option 3 puts the most valuable data on the storage with the weakest integrity checks and
caps it at one disk.

**The split:**

| Class | Backed by | Holds | Off-site copy |
|---|---|---|---|
| `longhorn` (default) | Each pinned worker's passed-through NVMe; local disks on bare-metal workers | Cluster-local data: rebuildable data, and small app state whose loss is covered by a backup | Only volumes in the `backup` group |
| `local-path` | Same disks (`data` user volume) | Apps that replicate themselves (CloudNativePG) | The app's own tool (barman-cloud) |
| `ceph-rbd` / CephFS | Proxmox Ceph | Critical or large data that must not be lost or outgrows one disk | See open choice 4 |

**Open choices, with recommendations.** Each is the owner's to make; the record moves to `stable` once they are.

1. **Observability (Prometheus, Loki, Alertmanager).** Recommend: `longhorn`, never backed up. All of it can be lost
   without harm and it must keep working when Ceph is down, since it is what shows Ceph is down. Alternative: a
   single-replica Longhorn class for rebuildable data, to save NVMe space; not worth a second class until space is tight.
2. **CloudNativePG.** Recommend: keep `local-path` (existing decision in [Storage classes](../storage/storage-classes.md)).
   CloudNativePG already keeps 3 replicas and barman-cloud sends WAL and base backups to B2, so neither Ceph nor Longhorn
   replication adds anything. Longhorn `strict-local` single-replica is the alternative if Longhorn's snapshots or UI
   turn out to be wanted.
3. **Gitea's repositories.** Recommend: `longhorn`, opted into the `backup` group (and `default`, to keep snapshots).
   The data is small; Gitea keeps working through a Ceph outage; B2 gives the off-site copy it lacks today; the
   database already restores from B2 on its own. Ceph's advantage is scrubbing and surviving the loss of the whole
   cluster without a restore, which matters less for a few private repos that also live on the machines that push to
   them. Alternative: `ceph-rbd`, which still needs its own off-site copy (choice 5).
4. **Immich's library.** Recommend: stays on Ceph, as the clearest case of critical, large data. Open sub-choice: keep
   `ceph-rbd` or move to a CephFS subvolume in the `csi` group ([CephFS layout](../storage/cephfs.md)). CephFS is
   recommended, because the NAS's Backrest could then copy it to B2 like the other shares, which RBD has no path for.
   That needs Talos 1.15 (kernel 7.0) for aes256k mounts.
5. **What goes to B2.** Recommend the rule: every volume that holds data not rebuildable from git or another source has
   an off-site copy, made by the tool closest to the data. CloudNativePG uses barman-cloud; Longhorn volumes use the
   opt-in `backup` group; CephFS data uses Backrest on the NAS. Rebuildable data (metrics, logs, caches, the Gitea
   runner's `/data`) has none. A `ceph-rbd` volume needs an answer before it is used for critical data; with choice 4 as
   recommended, none is. Velero or VolSync are not proposed: they would add a second backup path beside the three above.
6. **Which disks Longhorn gets.** Recommend: each pinned `prod` worker's NVMe (one Talos user volume shared by Longhorn
   and `local-path`, as today), plus local disks on the bare-metal workers (7050 Micro). Not the Ceph OSD SSDs, and not
   disks on Ceph RBD: a Longhorn replica on Ceph would bring back the dependency this split removes.

# Consequences

- Good: the cluster's own services, Gitea and the databases keep running when Ceph is down or being upgraded.
- Good: every piece of data that can't be rebuilt has a named off-site copy; Gitea's repositories gain one.
- Good: Ceph capacity goes to data that needs it.
- Bad: three storage systems stay (Longhorn, `local-path`, Ceph) and three backup paths (Longhorn, barman-cloud,
  Backrest).
- Bad: Longhorn volumes are tied to the pinned workers' NVMe; losing a host loses one replica until it is rebuilt.
- Bad: Longhorn's integrity checks cover snapshots, not the live head, so a Longhorn volume is less protected than Ceph.

# Confirmation

- No PVC on `prod` uses `ceph-rbd` or CephFS except those chosen under choice 4.
- Every PVC holding data that can't be rebuilt is in the Longhorn `backup` group, is CloudNativePG with barman-cloud,
  or is on CephFS covered by Backrest.
