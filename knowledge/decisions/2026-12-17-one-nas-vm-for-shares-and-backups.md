---
type: Decision
title: OpenMediaVault on one VM is the NAS (shares, backups, UI)
description: "One OMV VM serves CephFS share subvolumes over SMB, set up in its UI, with Debian's backports kernel for aes256k mounts, subvolume mounts from Ansible, and Backrest (restic to B2) beside it; supersedes the Kubernetes Samba pod."
tags: [decision, storage, ceph, cephfs, smb, backup, nas]
status: stable
x-home-ops-decided: 2026-12-17
x-home-ops-supersedes: [2026-12-12-smb-gateway-samba-container-on-kubernetes.md]
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-18T02:09:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-18T03:49:08Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../storage/cephfs.md
  - id: k8s-app
    resource: ../../kubernetes/apps/rook-ceph-pve/samba
  - id: samba-container
    resource: https://github.com/samba-in-kubernetes/samba-container
    title: "Proposed: OpenMediaVault on one VM is the NAS (shares, backups, UI)"
  - id: sambacc
    resource: https://github.com/samba-in-kubernetes/sambacc
    title: "Proposed: OpenMediaVault on one VM is the NAS (shares, backups, UI)"
  - id: ceph-smb-handler
    resource: https://github.com/ceph/ceph/blob/tentacle/src/pybind/mgr/smb/handler.py
    title: "Proposed: OpenMediaVault on one VM is the NAS (shares, backups, UI)"
  - id: backrest
    resource: https://github.com/garethgeorge/backrest
    title: "Proposed: OpenMediaVault on one VM is the NAS (shares, backups, UI)"
  - id: omv-kernel
    resource: https://github.com/OpenMediaVault-Plugin-Developers/openmediavault-kernel
    title: openmediavault-kernel (omv-extras plugin that installs the Proxmox kernel; the fallback)
  - id: cockpit-file-sharing
    resource: https://github.com/45Drives/cockpit-file-sharing
    title: 45Drives cockpit-file-sharing
  - id: borg2
    resource: https://www.borgbackup.org/releases/borg-2.0.html
    title: "Proposed: OpenMediaVault on one VM is the NAS (shares, backups, UI)"
---

# Context and problem

The owner wants one NAS experience on top of the Proxmox Ceph cluster: SMB shares of CephFS subvolumes, centralized
backups to S3 with borg or restic, and a good UI. Today `omv` (OpenMediaVault) mounts the CephFS root and runs restic;
`alexandria` tried 45Drives' Cockpit plugins on Ubuntu; and PR 354 built a stateless Samba pod on Kubernetes. The owner
liked the pod's cleanliness but also wants a dedicated machine with a NAS UI where shares and backups are set up.

What earlier work established (December 2026):

- **Kernel CephFS mounts need Linux 7.0+** for the aes256k cephx keys this cluster now uses (userspace: Ceph 20.2.4+ or
  19.2.6+). Ubuntu 26.04 has 7.0. Debian 13's stock kernel (6.12), Flatcar (6.18 in every channel) and Talos 1.14 (6.18)
  don't; Talos 1.15 (7.3, in release candidates) will. On OMV (Debian 13), Debian's trixie-backports kernel (7.3 in December 2026) has it.
  omv-extras' kernel plugin can install the Proxmox kernel instead, if backports ever lags.
- **Samba's `vfs_ceph_new` always mounts the CephFS root** (`ceph_mount(mnt, NULL)`, no subpath option), so its cephx
  user needs read access to the root's metadata on top of `rw` on the shares. Ceph's own smb module grants `rw` on `/`.
  The owner accepted that for the pod (2026-12-13), but a kernel mount of the share subvolumes avoids it.
- **sambacc** (the Samba project's container tooling, used by Ceph's smb module) builds Samba's config from JSON on
  every start. It is what lets a pod serve SMB with no host; a dedicated NAS host doesn't need it.
- **45Drives' Cockpit modules trail Ubuntu badly:** their repo setup accepted only focal, jammy and bookworm, and in
  2025 they said they weren't working on 24.04 support. On Ubuntu 26.04 there would be no supported UI for shares.
- **Borg 2** (the version with S3 through rclone) is still in testing; borg 1.4 has no S3 backend. Restic speaks S3
  natively, which fits Backblaze B2.
- The Talos cluster puts SMB down whenever it is down, and a pod gets no NIC on the Home VLAN, which the owner wants
  for L2 file access from laptops.

# Decision drivers

- A dedicated NAS UI for shares, users and backups. Settings made in a dedicated UI built for the job may live on the
  host (backed up with it); this is preferred to code for one-off, complex settings that are simple in a UI. Ansible
  is required for repeated work and for things with no dedicated UI (the CephFS mounts and their keys).
- Credentials that work from the internet (B2 keys) live in AWS Parameter Store, not SOPS
  ([decision](2026-12-12-internet-credentials-in-aws-parameter-store.md)).
- No admin key and no root access for the NAS's cephx user; rare Ceph operations in the Ceph dashboard.
- Backups leave the Ceph cluster.
- Serve the Home VLAN on L2 as well as Cluster Public. Rebuilds are rare, so a slow rebuild is acceptable.

# Considered options

1. **OpenMediaVault** on one VM, with a 7.0+ kernel from trixie-backports (today's `omv`, kept or rebuilt).
2. **Ubuntu 26.04 + Cockpit**, shares templated by Ansible (no 45Drives modules).
3. **Ubuntu + Cockpit with 45Drives' file-sharing modules** (tried on `alexandria`).
4. **ansible-nas** (an Ansible playbook of NAS and homelab containers on Ubuntu).
5. **TrueNAS SCALE.**
6. **Stateless Samba pod on Kubernetes** (PR 354), with backups as Kubernetes CronJobs.
7. **An immutable OS + Cockpit** on a dedicated VM: Fedora CoreOS, openSUSE MicroOS, Flatcar or Ubuntu Core.

# Outcome

**Chosen: option 1, OMV** (the owner, 2026-12-17). Once settings in a NAS UI are acceptable host state, OMV's database stops
counting against it, and it is the only option with a maintained UI for shares and users. The kernel is solved by
Debian's trixie-backports kernel (7.3 in December 2026). One VM does every NAS job; nothing is split with Kubernetes.

- **CephFS:** Ansible's `cephfs_client` role mounts each `share` subvolume (and, read-only, the `apps` subvolumes to
  back up) with a per-host cephx user whose caps list those paths only. That is the role's planned multi-mount step
  (`storage/cephfs.md`, migration step 1). OMV shared folders point at those mounts.
- **SMB and users:** set up in OMV's UI, on the kernel mounts. No `vfs_ceph_new`, so no root read.
- **Backups:** Backrest (restic with a web UI, schedules, retention, restore browsing) on the same VM, run through OMV's
  compose plugin. Its plans and repos are set in its UI. The only target is B2: a bucket on this cluster's own RGW
  would share its failures. B2 keys come from Parameter Store. Plans back up from CephFS snapshots (`.snap`) for
  consistency; CephFS snapshot schedules (dashboard) cover quick undo. Backrest stays on the NAS, not Kubernetes,
  because it reads the NAS's mounts and backups shouldn't stop when the cluster does.
- **Disks:** CephFS only. RBD disks aren't needed for data; at most a small one for Docker's data if the compose apps
  grow (`apps/compose-stacks.md`).
- **Failover:** the VM's disk is on Ceph RBD, so Proxmox HA restarts it on another node.

Why not the others:

- **2, Ubuntu + Cockpit:** stock 7.0 kernel and the same Ubuntu + Ansible pattern as komodo, but no UI for shares;
  every share and user would be Ansible code. The better pick if OMV's pending-changes banner and slow Salt apply
  outweigh its UI.
- **3, 45Drives modules:** the share UI option 2 lacks, but no support for current Ubuntu releases.
- **4, ansible-nas:** a large catalogue of apps built around local disks; a second, unfamiliar Ansible layout.
- **5, TrueNAS SCALE:** an appliance built on local ZFS pools; no supported way to add a Ceph client.
- **7, an immutable OS:** checked for the komodo rebuild in December 2026
  (`apps/compose-stacks.md`). Flatcar's kernel (6.18) can't
  mount with aes256k keys. Fedora CoreOS has a new enough kernel but no `ceph-common`, Samba or Cockpit in the base
  image; each would be layered with `rpm-ostree` or run as a container, and config applies only on first boot, so a
  change means a rebuild. MicroOS ships Cockpit and a new kernel, but its `ceph-common` is too old for aes256k keys.
  Ubuntu Core runs only snaps, with no Samba or Cockpit snaps to build a NAS from. None of them has a share UI. An
  immutable host suits interchangeable nodes, not a NAS whose value is a UI that keeps settings on the host; the
  owner reversed the same choice for komodo for the same reason.
- **6, the pod:** clean, but SMB fails with the cluster, no Home VLAN NIC, root-read caps until Talos 1.15, and no
  place for backups or a UI.

# Consequences

- Good: one host and one UI own shares, users and backups; mounts and keys stay in Ansible.
- Good: kernel mounts limited to subvolume paths; no root read; L2 access from the Home VLAN.
- Bad: OMV runs the backports kernel rather than Debian's stable one, and its UI apply is slow.
- Bad: OMV's and Backrest's settings are host state; the VM's disk needs its own backup (Proxmox Backup Server).
- Follow-ups: `cephfs_client` multi-mount, Backrest on the OMV VM, moving shares from the root
  mount to subvolumes, then retiring the root mount and the Kubernetes samba app (kept off in PR 354 as a reference).

# Confirmation

One OMV VM serves all SMB shares from CephFS subvolume mounts, its cephx caps list only subvolume paths, and Backrest
backs it up to B2.
