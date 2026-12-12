---
type: Decision
title: Every CephFS mount is a subvolume, grouped by data type
description: Each non-Proxmox CephFS mount is one subvolume; groups are kinds of data (share, apps, csi), not consumers; access is granted per subvolume.
tags: [decision, storage, ceph, cephfs]
status: stable
x-home-ops-decided: 2026-12-11
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-12T03:16:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T03:18:50Z" }
sources:
  - id: topic
    resource: ../storage/cephfs.md
  - id: fs-volumes
    resource: https://github.com/ceph/ceph/blob/tentacle/doc/cephfs/fs-volumes.rst
    title: Ceph docs, FS volumes and subvolumes (Tentacle)
---

# Context and problem

Some CephFS consumers mounted subvolumes (Paperless and Nextcloud in the `apps` group, Ceph CSI in its own group),
others the whole `apps` group or the root, with caps covering the whole file system. Shared data was partly in a
`share` group and partly in plain top-level directories. There was no rule for where new data goes or how it is divided.

# Considered options

1. Plain directories per consumer, with path-restricted caps.
2. One subvolume group per consumer (`nas`, `proxmox`, `apps`, ...), as first proposed in PR 343.
3. Every mount is a subvolume, and groups are kinds of data: `share` (generically shared data, served over SMB/NFS or
   used by several things), `apps` (data belonging to one app), `csi` (volumes a Kubernetes cluster provisions).

# Outcome

Option 3, as the owner put it in review: every mount should be a subvolume, but groups should be conceptually related
(consumer types or data types), because two consumers may share a subvolume and one consumer may need several groups.
Access is granted per subvolume, in each consumer's cephx caps.

- Option 1 works (quotas and snapshots work on any directory) but nothing records which directory is whose.
- Option 2 breaks as soon as consumers and data don't map one to one.

`csi` stays separate from `apps`: Ceph CSI creates, names and deletes the subvolumes in its group as PVCs come and go,
so nothing hand-made should sit there. Kubernetes reaches existing `apps` or `share` data through a static PV. Each
Kubernetes cluster gets its own CSI group.

# Consequences

- Good: each mount has a size (quota), snapshots and clones, and a path the Ceph dashboard shows.
- Subvolume paths contain a UUID. They are written into config as they are; the UUID isn't secret and changes only if
  the subvolume is recreated.
- Bad: OSD caps still cover the whole data pool (`allow rw tag cephfs data=cephfs`), so a stolen key could read raw
  objects of other subvolumes if it knew their inode numbers. `--namespace-isolated` subvolumes would close that, but only
  for new data and with more complex caps; not worth it here.

# Confirmation

No host mounts a group or the root except Proxmox; each host's caps list only the subvolume paths it mounts.
