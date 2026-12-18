---
type: Decision
title: Backrest is a Komodo stack on the NAS, reading its own read-only mounts
description: "Backrest runs on omv as a compose stack in git that Komodo deploys, not through OMV's compose plugin or on Kubernetes; it reads whole share and apps subvolume groups read-only as client.backup, separate from what OMV shares, with the B2 key from Parameter Store."
tags: [decision, storage, cephfs, backup, docker, komodo]
status: stable
x-home-ops-decided: 2026-12-18
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-18T22:14:00Z" }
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

What was true then:

- Talos 1.14 runs Linux 6.18, which can't kernel-mount CephFS with this cluster's aes256k keys; Talos 1.15 will.
- The Kubernetes platform itself is still being decided (Talos or k3s), and Longhorn already backs up Kubernetes volumes.
- `cephfs_client` mounted every path on a host as one cephx user.
- Komodo deploys the other Docker stacks from `stacks/` in git. OMV's compose plugin keeps a stack's file in OMV's
  database.

# Decision drivers

- Backups keep running when a cluster is down.
- What gets backed up is chosen independently of what OMV shares, with its own key.
- Settings in a UI built for the job (Backrest's plans and repos) may live on the host; the rest is in git.
- Credentials that work from the internet (the B2 key) live in AWS Parameter Store.

# Considered options

1. **Kubernetes Deployment** with a CephFS PVC (static PVs for existing subvolumes).
2. **OMV's compose plugin** on `omv`, as the NAS record said.
3. **Komodo stack on `omv`**: compose file in git, Komodo Periphery on the NAS.
4. **Komodo stack on the `docker` host**, which already mounts the `apps` group.

# Outcome

**Option 3** (the owner, 2026-12-18).

- **Deploy:** [`stacks/backrest`](../../stacks/backrest) in git, deployed by Komodo like the other stacks. `omv` joins
  the Periphery agents by name (`komodo_agents` in the static inventory: it isn't built by Terraform, so it has no
  tag). Its Docker stays OMV's (compose plugin); `komodo_periphery` skips its own Docker install there.
- **What it reads:** Ansible mounts the whole `share` and `apps` subvolume groups **read-only** under `/mnt/backup` as
  `client.backup`, a cephx user with `r` caps on those two paths only. `cephfs_client` now takes a user and mount
  options per mount. Plans in Backrest pick paths under those mounts, so a new subvolume is backed up without an Ansible
  change, and nothing about SMB users or OMV's shared folders applies: Backrest runs as root in its container.
- **Exception to [every mount is a subvolume](2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md):** these
  two mounts are whole groups. They are read-only and for backups only; listing every subvolume would make each new
  one an Ansible change before it is backed up.
- **Live paths, not snapshots:** the NAS record said to back up from CephFS `.snap`. Snapshot names change with each
  schedule run, which defeats restic's change detection, and a read-only user can't make its own. Plans read live
  paths; databases are backed up from their apps' own dumps.
- **Secrets:** the `backrest` Ansible role writes the B2 key from Parameter Store to `/etc/backrest/secrets` on `omv`,
  mounted read-only in the container. Backrest's repo settings read it with `${file:/secrets/...}`, so the key isn't
  in its config. The restic repo password stays in Backrest's config and is backed up offline.

Why not the others:

- **1, Kubernetes:** can't mount with aes256k keys on Talos 1.14; backups would stop with the cluster; ties backups to
  a platform still being chosen.
- **2, OMV's compose plugin:** works, but the compose file lives in OMV's database rather than git, and it is the only
  stack not deployed by Komodo.
- **4, the `docker` host:** would work, but it runs the apps being backed up and mounts with the shared `client.docker`
  key; the NAS has the 7.3 kernel, Proxmox HA, and is the storage box already.

# Consequences

- Good: the stack is in git and deployed like every other. Its persistent state (UI settings, operation log) lives on
  the CephFS subvolume `apps/backrest`, so a rebuilt VM picks it up and the read-only `apps` mount backs it up too.
  The owner keeps persistent data on CephFS, which is more portable than an RBD disk; ephemeral data such as restic's
  cache stays in a Docker volume.
- Good: backup scope is independent of SMB, with its own read-only key; new subvolumes are covered automatically.
- Bad: `omv` now runs Komodo Periphery beside OMV, and Docker there is installed by OMV, not Ansible.
- Bad: read-only sources mean restores go to a download or a scratch path, not in place.
- The UI is served at `backrest.<domain>` by the host's Traefik ([decision](2026-12-18-traefik-on-each-docker-host.md)).

# Confirmation

`stacks/backrest` runs on `omv` through Komodo, its sources are the read-only `client.backup` mounts under
`/mnt/backup`, and no B2 key appears in git or in Backrest's config.
