---
type: Decision
title: One CephFS file system, and Proxmox keeps its defaults
description: Keep the single Proxmox-made CephFS with Proxmox's storage at its root; everything else goes under /volumes; no dedicated file system for Proxmox.
tags: [decision, storage, ceph, cephfs, proxmox]
status: stable
x-home-ops-decided: 2026-12-11
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-12T03:16:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T03:20:49Z" }
sources:
  - id: topic
    resource: ../storage/cephfs.md
---

# Context and problem

The Proxmox Ceph cluster has one CephFS file system, `cephfs`, made by `pveceph fs create`. Proxmox's `cephfs` storage
(ISOs, snippets, import images) mounts its root, and so do other consumers such as the NAS VM, so data of several kinds
sat in top-level directories next to Proxmox's. The question was whether Proxmox should get a file system of its own,
or a subdirectory or subvolume, to keep it apart from everything else.

# Decision drivers

- It is Proxmox's Ceph cluster: the owner doesn't want to stray from Proxmox's defaults, only to keep other uses from
  interfering with Proxmox.
- The cluster is close to full, so extra pools and placement groups cost something.
- Proxmox's CephFS content is small and rarely written.

# Considered options

1. One file system; Proxmox keeps its storage at the root; every other use goes under `/volumes`.
2. One file system; move Proxmox's storage into a subvolume (the storage's `subdir` option).
3. A second file system just for Proxmox (`pveceph fs create` supports several; a storage's `fs-name` picks one).

# Outcome

Option 1. Proxmox's use stays exactly as Proxmox sets it up, and other uses under `/volumes` don't touch its directories.

- Option 2 strays from Proxmox's defaults for little gain.
- Option 3 needs its own active MDS and its own metadata and data pools. With one MDS per node, two file systems leave
  one standby shared by both instead of two for one, and the pools add placement groups to a nearly full cluster, all
  for a few ISOs and snippets. It would be worth it for a separate failure domain or MDS load, or to mirror a whole file
  system. A different pool, replication or device class doesn't need it: a subvolume or group can use its own data pool
  (`--pool_layout`).

# Consequences

- Good: nothing changes for Proxmox or Terraform (`cephfs:snippets/...` and `cephfs:iso/...` volume IDs stay as they are).
- Bad: one MDS problem affects every consumer at once.
- The root is not empty: it holds Proxmox's directories next to `/volumes`. Only Proxmox mounts it.
