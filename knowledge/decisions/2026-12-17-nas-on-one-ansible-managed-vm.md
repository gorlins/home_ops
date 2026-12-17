---
type: Decision
title: "Proposed: one Ansible-managed Ubuntu VM is the NAS (SMB, backups, UI)"
description: "Draft, not decided: kingsley, an Ubuntu 26.04 VM configured by Ansible, serves CephFS share subvolumes over SMB with sambacc, runs restic backups to S3 through Backrest, and shows status in Cockpit; replaces omv and the Kubernetes SMB pod."
tags: [decision, storage, ceph, cephfs, smb, backup, nas]
status: draft
x-home-ops-decided: 2026-12-17
x-home-ops-confidence: inferred
generated: { by: "process:claude-code", at: "2026-12-17T13:42:00Z" }
sources:
  - id: topic
    resource: ../storage/cephfs.md
  - id: k8s-app
    resource: ../../kubernetes/apps/rook-ceph-pve/samba
  - id: samba-container
    resource: https://github.com/samba-in-kubernetes/samba-container
    title: samba-container (Samba in Kubernetes)
  - id: sambacc
    resource: https://github.com/samba-in-kubernetes/sambacc
    title: sambacc
  - id: ceph-smb-handler
    resource: https://github.com/ceph/ceph/blob/tentacle/src/pybind/mgr/smb/handler.py
    title: Ceph smb mgr module, config generation (Tentacle)
  - id: backrest
    resource: https://github.com/garethgeorge/backrest
    title: Backrest, a web UI and scheduler for restic
  - id: borg2
    resource: https://www.borgbackup.org/releases/borg-2.0.html
    title: Borg 2.0 (still in testing)
---

# Context and problem

The owner wants one NAS experience on top of the Proxmox Ceph cluster: SMB shares of CephFS subvolumes, maybe some
RBD-backed disks, centralized backups to S3 with borg or restic, and a good UI. Today `omv` (OpenMediaVault) mounts the
CephFS root and runs restic; `alexandria` tried 45Drives' Cockpit plugins; and PR 354 built a stateless Samba pod on
Kubernetes. The owner liked the stateless pod's cleanliness but also wants a dedicated machine where backups and the
like are configured in one place.

What earlier work established (December 2026):

- **Kernel CephFS mounts need Linux 7.0+** for the aes256k cephx keys this cluster now uses (userspace: Ceph 20.2.4+ or
  19.2.6+). Ubuntu 26.04 has 7.0. Debian 13 (6.12), Flatcar (6.18 in every channel) and Talos 1.14 (6.18) don't;
  Talos 1.15 (7.3, in release candidates) will.
- **Samba's `vfs_ceph_new` always mounts the CephFS root** (`ceph_mount(mnt, NULL)`, no subpath option), so its cephx
  user needs read access to the root's metadata on top of `rw` on the shares. Ceph's own smb module grants `rw` on `/`.
  The owner accepted that for the pod (2026-12-13), but a kernel mount of the share subvolumes avoids it.
- **sambacc** (the Samba project's container tooling, used by Ceph's smb module) builds Samba's whole config, users and
  groups from JSON on every start, so a Samba host keeps no Samba state of its own.
- **Borg 2** (the version with S3 through rclone) is still in testing; borg 1.4 has no S3 backend. Restic speaks S3
  natively, which fits Ceph RGW (`https://ceph.<domain>:7443`) and Backblaze B2.
- Flux and the Talos cluster are good at stateless services but put SMB down whenever that cluster is down, and a pod
  doesn't get a NIC on the Home VLAN, which the owner wants for L2 file access from laptops.

# Decision drivers

- Everything declarative: Ansible for hosts, secrets in SOPS, no host-local state beyond data volumes, rare Ceph
  operations (subvolumes, caps, snapshot schedules, quotas) in the Ceph dashboard.
- No admin key and no root access for the NAS's cephx user.
- One place to look at shares, backups and health.
- Serve the Home VLAN on L2 as well as Cluster Public.

# Considered options

1. **OpenMediaVault** with CephFS mounted (today's `omv`).
2. **Ubuntu + Cockpit with 45Drives' file-sharing modules** (tried on `alexandria`).
3. **ansible-nas** (an Ansible playbook of NAS and homelab containers on Ubuntu).
4. **TrueNAS SCALE.**
5. **Stateless Samba pod on Kubernetes** (PR 354), with backups as Kubernetes CronJobs.
6. **One Ubuntu 26.04 VM managed by Ansible** ("kingsley"): kernel CephFS mounts, Samba from sambacc, Backrest for
   restic, Cockpit for status.

# Outcome

**Proposed (not decided): option 6.** It keeps what the owner liked about the pod (all config in git, regenerated on
every start, no UI-held state) and adds what the pod couldn't give: a machine that owns backups, a NIC on the Home
VLAN, kernel mounts with caps limited to the subvolumes, and no dependency on the Kubernetes cluster.

- **CephFS:** `cephfs_client` mounts each `share` subvolume (and, read-only, the `apps` subvolumes to back up) with a
  `client.kingsley` user whose caps list those paths only. This is the role's planned multi-mount step
  (`storage/cephfs.md`, migration step 1).
- **SMB:** the same `samba-server` container and `config.json`/`users.json` as PR 354, run with Docker or Podman and
  templated by Ansible from vars and SOPS, serving the kernel-mounted paths instead of `vfs_ceph_new`.
- **Backups:** Backrest (restic with a web UI, schedules, retention, restore browsing). Its `config.json` (repos,
  plans) is templated by Ansible; S3 keys come from SOPS; its operation log is a cache that can be lost. Targets: an
  RGW bucket for fast local restores and B2 for an off-site copy. Plans back up from CephFS snapshots (`.snap`) for
  consistency. CephFS snapshot schedules (dashboard) cover quick undo.
- **RBD disks:** Proxmox VM disks on the `cephy` pool, declared in Terraform (`additional_disks`), formatted and
  mounted by Ansible. Replacing the VM deletes them (AGENTS.md), so anything there must be backed up or disposable.
- **UI:** Cockpit (in Ubuntu's archive) for health, storage, logs and a terminal; Backrest for backups; the Ceph
  dashboard for subvolumes, quotas and snapshots. Shares and users stay in git; nothing in a UI is the source of truth.
- **Failover:** the VM's disk is on Ceph RBD, so Proxmox HA restarts it on another node.

Why not the others:

- **1, OMV:** its UI writes every setting into its own database (`/etc/openmediavault/config.xml`) and regenerates
  the files from it, so Ansible can't own the config and a rebuild means restoring that database. Debian 13's stock kernel
  (6.12) can't mount with aes256k keys. Its strength, backups and
  shares in one UI, is exactly the state that lives outside git.
- **2, 45Drives Cockpit modules:** file sharing keeps shares in Samba's registry on the host, outside git; the
  packages trail Ubuntu releases; and the setup tried on `alexandria` leaned on a broad Ceph key. Plain Cockpit keeps the
  useful part (status) without owning config.
- **3, ansible-nas:** a large catalogue of apps built around local disks; it would be a second, unfamiliar Ansible
  layout to use one Samba role from.
- **4, TrueNAS SCALE:** an appliance built on local ZFS pools; no supported way to add a Ceph client.
- **5, the pod:** clean, but SMB fails with the cluster, no Home VLAN NIC, root-read caps until Talos 1.15, and
  backups would need their own Kubernetes plumbing with no UI. Its sambacc config carries over to option 6 unchanged.

# Consequences

- Good: one host owns shares, backups and their schedules; all of it rebuilds from git and SOPS.
- Good: kernel mounts limited to subvolume paths; no root read; data stays fast on L2 from the Home VLAN.
- Bad: a pet VM to patch (unattended-upgrades) and an Ansible role to write for Samba and Backrest.
- Bad: the Backrest UI can edit its config; edits there are overwritten on the next Ansible run unless copied back.
- Follow-ups: `cephfs_client` multi-mount, a `nas` role (sambacc container, Backrest, Cockpit), Terraform for the VM
  with `cluster` and `home` NICs, moving `omv`'s shares and restic jobs over, then retiring `omv` and the
  Kubernetes samba app.

# Confirmation

`kingsley` is the only host serving SMB from CephFS, its shares and backup plans are in git, its cephx caps list only
subvolume paths, and `omv` is gone.
