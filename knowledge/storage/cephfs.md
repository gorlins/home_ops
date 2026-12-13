---
type: Platform Component
title: CephFS layout
description: How the Proxmox CephFS file system is shared between Proxmox, NAS gateways, Docker hosts and Kubernetes, and the plan to put every non-Proxmox mount in a subvolume grouped by data type.
tags: [storage, ceph, cephfs, proxmox, migration]
generated: { by: "process:claude-code", at: "2026-12-13T04:47:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-13T05:48:02Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-12T03:47:43Z", x-home-ops-via: pr }
sources:
  - id: cephfs-client-role
    resource: ../../ansible/roles/cephfs_client
  - id: pve-ceph-role
    resource: ../../ansible/roles/pve_ceph
  - id: vms-playbook
    resource: ../../ansible/playbooks/vms.yml
  - id: proxmox-tf
    resource: ../../proxmox.tf
  - id: paperless-stack
    resource: ../../stacks/paperless/docker-compose.yml
  - id: nextcloud-stack
    resource: ../../stacks/nextcloud_aio/docker-compose.yml
  - id: samba-app
    resource: ../../kubernetes/apps/rook-ceph-pve/samba
  - id: rook-import
    resource: ../../scripts/rook/import-external-cluster.sh
  - id: vfs-ceph-new
    resource: https://www.samba.org/samba/docs/current/man-html/vfs_ceph_new.8.html
    title: Samba vfs_ceph_new man page
  - id: fs-volumes
    resource: https://github.com/ceph/ceph/blob/tentacle/doc/cephfs/fs-volumes.rst
    title: Ceph docs, FS volumes and subvolumes (Tentacle)
---

# Current state

There is one CephFS file system, `cephfs`, created by Proxmox (`pveceph fs create`) on the Proxmox Ceph cluster
([Proxmox](../hardware/proxmox.md)). It has grown without a plan: some consumers use subvolumes, others plain
directories at the root.

| Consumer | cephx user | What it mounts | Where it's defined |
|----------|-----------|----------------|--------------------|
| Proxmox storage `cephfs` (ISOs, snippets, `import`) | `client.admin` | The **root** `/`, at `/mnt/pve/cephfs` on every node | Proxmox `storage.cfg` (by hand); used by [`proxmox.tf`](../../proxmox.tf) and [`coreos.tf`](../../coreos.tf) |
| NAS (`omv`, SMB shares, restic backups) | `client.omv` | The **root**, at `/mnt/cephfs`. Shared data is partly in the `share` subvolume group, partly in plain directories (the old restic paths point at `/share` at the root) | [`cephfs_client`](../../ansible/roles/cephfs_client) role (VM tag `cephfs-client`) |
| Docker hosts `docker`, `komodo` | `client.docker` (shared) | The whole `apps` subvolume group, at `/mnt/app_data` | Private repo's `cephfs_client` role (not ported yet) |
| Paperless stack | (via the Docker host) | Subvolume `apps/paperless`, by its UUID path | [`stacks/paperless`](../../stacks/paperless/docker-compose.yml) |
| `nextcloud-aio` | `client.nextcloud` | Subvolume `apps/nextcloud`, at `/mnt/ncdata` (AIO's datadir, which can't move) | Private repo's `cephfs_client` role |
| SMB gateway `samba` (Talos pod, not deployed until its one-time setup is done) | `client.smb` | Each share's subvolume in `share`, through libcephfs (no kernel mount) | [`kubernetes/apps/rook-ceph-pve/samba`](../../kubernetes/apps/rook-ceph-pve/samba) |
| Rook / Ceph CSI on Talos (external cluster) | `client.csi-cephfs-*` | Whatever subvolume group the import script was given (default `csi`) | [`import-external-cluster.sh`](../../scripts/rook/import-external-cluster.sh), run by hand; no CephFS PVC is defined in git (Immich uses `ceph-rbd`) |
| Old Docker Swarm data | `client.admin` (old) | `/docker` at the root (homepage, an older Paperless) | Private repo, `portainer_swarm` and `homepage` roles; probably unused |

The `cephfs_client` role mounts one path per host, and the cephx user is created by hand with caps that cover the
whole file system (`ceph fs authorize cephfs client.<host> / rw`, but with an aes256k key; see
[Ansible](../hardware/ansible.md)). Nothing in git creates subvolume groups or subvolumes, sets quotas, or
schedules snapshots.

# Target layout

Proxmox keeps CephFS the way it set it up. Everything else lives in subvolumes under `/volumes`, so it can't get in
Proxmox's way, and nothing but Proxmox (with the admin key) mounts the root.

```text
cephfs:/
├── template/, snippets/, import/, dump/   Proxmox storage "cephfs", Proxmox's default layout, left alone
└── volumes/                               managed by the mgr volumes module
    ├── share/<name>/<uuid>     shared data: anything served over SMB/NFS or used by several things
    ├── apps/<app>/<uuid>       data that belongs to one app: paperless, nextcloud, ...
    ├── csi/csi-vol-<uuid>/...  volumes that Kubernetes provisions and owns (Ceph CSI, through Rook)
    └── _deleting, _index, ...  mgr internals, never touched by hand
```

- **Every mount is a subvolume.** A host or app mounts a subvolume, never a group or the root. That gives each
  mount a size (quota), snapshots and clones, and a path that `ceph fs subvolume getpath` and the dashboard can show.
- **Groups are data types, not consumers.** A group says what kind of data its subvolumes hold, not who reads it.
  One subvolume can be used by several consumers (an SMB gateway and an app reading the same share), and one consumer
  can use subvolumes from several groups (a Docker host with its apps' data and a share). Access is granted per
  subvolume, in the consumer's cephx caps.
- **`csi` stays separate from `apps`.** Ceph CSI creates, names (`csi-vol-<uuid>`) and deletes the subvolumes in its
  group when PVCs come and go, so nothing hand-made should sit next to them. When Kubernetes needs data that already
  exists in `apps` or `share` (say Paperless moves into the cluster), it mounts that subvolume as a static PV
  instead of copying it into `csi`. Each Kubernetes cluster gets its own CSI group, so a second cluster (k3s)
  can't see or delete the first one's volumes.
- **Paths are written down as they are.** A subvolume's path, UUID included, goes into config as-is (as the Paperless
  stack already does). The UUID isn't secret, and it only changes if the subvolume is recreated.
- **Big picture in git, rare operations in the dashboard.** Creating a subvolume, resizing it, changing a user's caps,
  or adding a snapshot schedule is rare, and the Ceph dashboard (CephFS → Subvolumes, Users) does each one well. There is
  no Ansible module for them, and raw `ceph` commands in Ansible aren't wanted. So this concept records which groups
  exist and what goes in each, and hosts record which subvolume they mount (`cephfs_client` variables); the
  subvolumes and caps themselves are made in the dashboard. Kubernetes declares its own (Rook's `CephFilesystemSubVolumeGroup`, PVCs).
- **Quotas and snapshots** are set per subvolume in the dashboard. Quotas matter while the cluster is close to full:
  a runaway app fills its subvolume instead of the cluster.

## SMB/NFS gateways

SMB shares come from one gateway, the `samba` app on the Talos cluster ([README](../../kubernetes/apps/rook-ceph-pve/samba/README.md)):
the Samba project's `samba-server` container, configured by sambacc on every start, as Ceph's `smb` mgr module does under
cephadm. Shares are listed in its `config.json`, one per `share` subvolume; users are in its SOPS secret. Samba reaches
each subvolume through `vfs_ceph_new` as `client.smb`, which can write anywhere in the `share` group and read the root's
metadata (the module mounts the root first), and nothing else. It needs no admin key and no kernel mount, so the Talos
kernel's lack of aes256k support doesn't matter. `omv` still serves the older shares from the root until they move
(step 3 below); `alexandria` and its 45Drives plugins are superseded. NFS has no gateway yet.

# Migration plan

Each step stands on its own and leaves everything working. Data moves are one-off and done by hand (runbooks in
`NOTES.md`); what hosts mount is in Ansible.

1. **`cephfs_client` mounts subvolumes.** Let the role take a list of mounts (subvolume path, mount point) per host,
   and port the Docker hosts' mounts from the private repo: `docker`/`komodo` mount `apps/paperless` (and whatever else
   they run) instead of the whole `apps` group, and `nextcloud-aio` mounts `apps/nextcloud` at `/mnt/ncdata`. Each host
   gets its own cephx user whose caps list those paths (made in the dashboard), replacing the shared `client.docker`.
   This lines up with rebuilding those hosts on Ubuntu 26.04. No data moves: both apps are already subvolumes.
2. **Leftovers at the root.** Check that `/docker` (old Swarm data) is unused, snapshot it, and delete it.
3. **Shared data.** Copy each shared directory still outside `share` into its own new subvolume in `share`, one at a
   time (rsync, check, delete the source), so the cluster never needs room for more than one extra copy. Lower priority;
   nothing breaks while it waits. (Renaming a directory into `/volumes` and letting the mgr adopt it as a "legacy"
   subvolume would avoid the copy, but leaves a v1 subvolume on a compatibility path.) Serve each one from the `samba`
   gateway, then point what `omv` still does (restic backups) at those subvolumes instead of the root.
4. **Kubernetes.** Confirm the CSI group's name and that it holds only CSI volumes. If CephFS PVCs are wanted
   (shared RWX volumes), add the `cephfs` StorageClass to git.

At the end, only Proxmox mounts the root, and every other mount is one subvolume with its own caps.

# Decisions

- [Serve CephFS shares over SMB from a samba-container pod on Kubernetes](../decisions/2026-12-12-smb-gateway-samba-container-on-kubernetes.md) (2026-12-12)
- [Every CephFS mount is a subvolume, grouped by data type](../decisions/2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md) (2026-12-11)
- [One CephFS file system, and Proxmox keeps its defaults](../decisions/2026-12-11-one-cephfs-proxmox-keeps-defaults.md) (2026-12-11)
