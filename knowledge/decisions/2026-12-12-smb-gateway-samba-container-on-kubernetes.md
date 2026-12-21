---
type: Decision
title: "Superseded: Serve CephFS shares over SMB from a samba-container pod on Kubernetes"
description: "Superseded by 2026-12-17-one-nas-vm-for-shares-and-backups.md (OMV is the NAS). Was: SMB shares of `share` subvolumes come from the Samba project's samba-server container with sambacc, run by Flux in Kubernetes (today the Talos cluster's worker VMs, namespace rook-ceph-pve) and reaching CephFS through vfs_ceph_new as client.smb; no NAS VM."
tags: [decision, storage, ceph, cephfs, smb]
status: deprecated
superseded_by: 2026-12-17-one-nas-vm-for-shares-and-backups.md
x-home-ops-decided: 2026-12-12
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-18T01:09:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-18T03:49:08Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-13T05:48:02Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../storage/cephfs.md
  - id: app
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
---

# Context and problem

The owner wants CephFS subvolumes shared over SMB as cleanly as possible. On a cephadm cluster the `smb` mgr module
would do it: it runs the Samba project's `samba-server` container, configured by sambacc from a JSON document, with
Samba reaching CephFS through `vfs_ceph_new`. Proxmox's Ceph has no cephadm, so that module can't deploy anything.
Shares were served by `omv` (mounting the CephFS root) and tried on the `alexandria` VM with 45Drives' Cockpit
plugins, which keep shares in Samba's registry, outside git, and seemed to want the admin key. The owner dropped the
wish for a share-management UI in favour of a gateway with no state and nothing to manage.

# Decision drivers

- No host-local state; config in git, secrets in SOPS; no ad-hoc commands beyond rare dashboard operations.
- No admin key: a cephx user limited to the `share` group (see the [subvolume decision](2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md)).
- aes256k cephx keys, which kernel clients read only from Linux 7.0.
- Room to join an Active Directory domain later.

# Considered options

1. Ubuntu or Rocky VM with Cockpit and the 45Drives file-sharing plugin.
2. Flatcar VM, configured by Butane/Ignition, running samba-container.
3. samba-container as a compose stack on the komodo Docker host.
4. samba-container as a pod in Kubernetes, deployed by Flux.

# Outcome

Option 4, chosen by the owner on 2026-12-12. The choice is Kubernetes, not Talos in particular: it runs on the Talos
cluster today because that is where Rook's link to the Proxmox Ceph lives. It is the closest copy of what Ceph's smb module does (same image, same
sambacc config, same share options), and Flux already gives it what the module's orchestration would: config from
git, secrets from SOPS, image updates through Renovate, and a restart on another node when one fails. Samba uses
`vfs_ceph_new` (libcephfs in the image), so nothing is mounted on the node.

- Option 1: the UI's state lives in Samba's registry, not in git, and the plugins update slowly for Ubuntu.
- Option 2: Flatcar includes the CephFS kernel module, but its newest kernel (6.18 in every channel, December 2026)
  can't read aes256k keys. Ignition runs once, so every share or password change would rebuild the VM, and the cephx
  key and passwords would sit in an Ignition snippet on the CephFS root.
- Option 3: works with the same container and config, but on one pet host with no failover.

# Consequences

- Good: adding a share is a subvolume in the dashboard plus one entry in `config.json`; users are one entry in the
  SOPS secret. Nothing to patch or back up on a host.
- Good: the pod runs only on the Talos worker VMs, which sit on the Ceph hosts. A Ceph client reads from OSDs on all
  hosts, so a VM on a Ceph host wouldn't be closer to the data.
- Bad: SMB is down while its Kubernetes cluster is down. The same config runs as a compose stack if that ever matters.
- Bad: one smbd, no CTDB. A failover drops open handles (clients reconnect) and takes about 30 seconds plus pod start.
- **Exception to the subvolume decision's confirmation rule**: `client.smb` has `rw` on the whole `share` group rather
  than on each subvolume, so a new share needs no caps change, and `r` on the root's metadata, because `vfs_ceph_new`
  always mounts the root before opening a share's path. It still can't write outside `/volumes/share`. The owner
  accepted the root `r` (2026-12-12): only the Samba pod holds the key, SMB users stay inside their shares, every CephFS
  key's OSD caps already reach the whole data pool, and cephadm's smb module grants `rw` on `/`. The alternative, a
  kernel mount of `/volumes/share` through a Ceph CSI static PV with no root access, waits for Talos 1.15 (Linux 7.3,
  which reads aes256k keys); revisit then.
- The pod runs in the `rook-ceph-pve` namespace so an init container can build `ceph.conf` from Rook's monitor list.
- The cephx key is committed (SOPS, Flux's key), unlike the hosts' keys, which Ansible reads from the cluster. It works
  only on the LAN.
- AD later: sambacc joins a domain with `"security": "ads"` and a join secret, as the smb module does.

# Confirmation

The gateway's shares are all in `kubernetes/apps/rook-ceph-pve/samba/config.json`, its users in the SOPS secret, and no other
host serves SMB from CephFS once `omv`'s shares have moved.
