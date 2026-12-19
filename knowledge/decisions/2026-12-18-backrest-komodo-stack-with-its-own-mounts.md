---
type: Decision
title: Backrest is a Komodo stack on the NAS, reading its own read-only mounts
description: "Backrest runs on omv as a compose stack in git that Komodo deploys, not through OMV's compose plugin or on Kubernetes; it reads whole share and apps subvolume groups read-only as client.backup, separate from what OMV shares, with the B2 key from Parameter Store."
tags: [decision, storage, cephfs, backup, docker, komodo]
status: stable
x-home-ops-decided: 2026-12-18
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-18T23:57:37Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-19T00:20:12Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../storage/cephfs.md
  - id: stack
    resource: ../../stacks/backrest
  - id: nas-record
    resource: 2026-12-17-one-nas-vm-for-shares-and-backups.md
  - id: backrest-secrets
    resource: https://github.com/garethgeorge/backrest/blob/v1.15.1/internal/secret/secret.go
    title: Backrest's ${VAR} and ${file:/path} expansion (v1.15.1)
---

# Context and problem

[OpenMediaVault on one VM is the NAS](2026-12-17-one-nas-vm-for-shares-and-backups.md) put Backrest on the NAS VM
(`omv`), run through OMV's compose plugin, backing up the NAS's own share mounts from CephFS snapshots. Before it was
deployed, the owner asked again how to run it: a Kubernetes Deployment with a CephFS PVC, a Docker stack through OMV's
compose plugin, or a Komodo stack, and added that backups need not follow OMV's users and shares: some data may be
backed up differently from how it is exposed over SMB.

This record replaces only the Backrest part of the NAS record (where it runs, how it is deployed, what it reads). The
rest of that record (OMV as the NAS, shares and users in its UI, Ansible mounts, B2 as the only target) stands.

Talos 1.14 runs Linux 6.18, which can't kernel-mount CephFS with this cluster's aes256k keys (Talos 1.15 will), and
the Kubernetes platform itself is still being decided.

# Decision drivers

- Backups keep running when a cluster is down.
- What gets backed up is chosen independently of what OMV shares, with its own key.
- Deployed from git like the other stacks.

# Considered options

1. **Kubernetes Deployment** with a CephFS PVC (static PVs for existing subvolumes).
2. **OMV's compose plugin** on `omv`, as the NAS record said.
3. **Komodo stack on `omv`**: compose file in git, Komodo Periphery on the NAS.
4. **Komodo stack on the `docker` host**, which already mounts the `apps` group.

# Outcome

**Option 3** (the owner, 2026-12-18).

- **Own read-only mounts:** Backrest reads the whole `share` and `apps` groups read-only as `client.backup`, so
  what is backed up doesn't depend on OMV's shares or SMB users, and a new subvolume is covered without a change.
  This is an exception to [every mount is a subvolume](2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md):
  listing each subvolume would make every new one an Ansible change before it is backed up.
- **Live paths, not snapshots:** the NAS record said to back up from CephFS `.snap`. Snapshot names change with each
  run, which defeats restic's change detection, and a read-only user can't make its own.
- **State on CephFS:** Backrest's config and operation log live on the subvolume `apps/backrest`, which survives a
  rebuilt VM and is itself backed up; restic's cache is ephemeral and stays in a Docker volume.

Why not the others:

- **1, Kubernetes:** can't mount with aes256k keys on Talos 1.14; backups would stop with the cluster; ties backups to
  a platform still being chosen.
- **2, OMV's compose plugin:** works, but the compose file lives in OMV's database rather than git, and it is the only
  stack not deployed by Komodo.
- **4, the `docker` host:** would work, but it runs the apps being backed up and mounts with the shared `client.docker`
  key; the NAS has the 7.3 kernel, Proxmox HA, and is the storage box already.

# Consequences

- Good: deployed from git like every other stack, independent of any cluster.
- Bad: `omv` runs Komodo Periphery beside OMV, with Docker installed by OMV rather than Ansible.
- Bad: read-only sources mean restores go to a download or a scratch path, not in place.

# Confirmation

Backrest runs on `omv` through Komodo and its sources are the read-only `client.backup` mounts.
