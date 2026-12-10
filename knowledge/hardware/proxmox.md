---
type: Platform Component
title: Proxmox
description: The Proxmox VE cluster, its Ceph storage, and the Terraform-built VM templates.
tags: [proxmox, ceph, terraform, iac]
generated: { by: "process:claude-code", at: "2026-12-10T14:00:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:42:24Z" }
sources:
  - id: proxmox-tf
    resource: ../../proxmox.tf
  - id: main-tf
    resource: ../../main.tf
  - id: proxmox-modules
    resource: ../../modules/proxmox
  - id: coreos-tf
    resource: ../../coreos.tf
  - id: butane
    resource: ../../butane
  - id: pve-ceph-role
    resource: ../../ansible/roles/pve_ceph
---

# Current state

- Nodes are named `pve-*`. VM templates are built on `pve-3`.
- Datastores: `local-lvm` (one per node), `cephy` (Ceph RBD, shared), `cephfs` (ISOs and snippets).
- The Ceph manager metrics endpoints are 10.10.10.63, .64 and .72 (port 9283). These are the Ceph hosts.
- The Ceph mgr dashboard is enabled by the `pve_ceph` Ansible role ([`dashboard.yml`](../../ansible/roles/pve_ceph/tasks/dashboard.yml)),
  which also installs its optional Python dependencies. It was off from May to December 2026 after Proxmox's early
  Ceph 20.2 packages crashed it (missing `smb` mgr module); 20.2.5 fixed that.
- The cluster VMs use the `cluster` bridge.
- Templates are defined in [`proxmox.tf`](../../proxmox.tf): Ubuntu 20/22/24/26 LTS, Debian 12/13, openSUSE MicroOS.
  A cloud-init vendor snippet installs `qemu-guest-agent`.
- [`coreos.tf`](../../coreos.tf) can build a Fedora CoreOS image and a test VM, configured from a Butane template in
  [`butane/`](../../butane) that Terraform turns into Ignition and passes as cloud-init vendor data. It is switched off
  (`fcos_enabled = false`) and kept for a possible move of the k3s nodes; what it taught is in `butane/README.md`.
- **S3 (Ceph RGW)** runs on every Proxmox node, set up by the `pve_ceph` Ansible role
  ([`ansible/roles/pve_ceph/README.md`](../../ansible/roles/pve_ceph/README.md)): one radosgw per node on localhost, served over
  TLS by the node's nginx on port 7443, with S3 users and buckets declared in inventory vars.
- Terraform state lives in HCP Terraform (org `soybagel`, workspace `local`). Secrets come from SOPS (see [Secrets](../gitops/secrets.md)).

# Decisions

## Run cluster nodes as Proxmox VMs on local storage

- **Confidence:** confirmed

**Why:** VMs give snapshots and quick rebuilds. Talos VM disks are on **local Proxmox storage only**, not Ceph.
Ceph is reached only through `ceph-rbd` PVs (Rook in external mode; see [Storage classes](../storage/storage-classes.md)).
The Optiplex runs Talos on bare metal so it has direct access to its Intel iGPU
(its image includes `i915`/`xe`).

**Trade-offs:** The Talos cluster depends on Proxmox. Only PVs using `ceph-rbd` depend on Ceph.

## Build VM templates with Terraform (bpg/proxmox)

- **Confidence:** confirmed

**Why:** Building templates by hand can't be reproduced. Terraform downloads
cloud images into shared storage with pinned checksums, which Renovate can update.

**Alternatives:** Building them by hand. Packer.

**Trade-offs:** The Talos VMs themselves aren't (fully) managed by Terraform. A Talos
module exists in [`modules/talos_cluster`](../../modules/talos_cluster), but the call to it
in `main.tf` is commented out. See [Talos cluster](../clusters/talos-cluster.md).

## Set up Ceph RGW with Ansible, one gateway per node

- **Decided:** 2026-12-10 (agent, from the owner's ask) · **Confidence:** proposed

**Why:** Proxmox doesn't support RGW and has no tooling for it, and a daemon set up by hand on one node drifted from
anything written down. The owner wants it declarative, so the `pve_ceph` role does what cephadm would: the cephx user
(aes256k), the keyring, the daemon, its settings and the S3 users and buckets. A gateway on every node means S3 doesn't
depend on one node being up. Settings go in the monitors' config database, because `/etc/pve/ceph.conf` is shared and
overrides it. TLS is done by the nginx the nodes already run for the web UI, with the same certificate.

**Alternatives:** RGW in Kubernetes through Rook's external mode (`cephObjectStores` in `rook-ceph-pve`): it would make S3
depend on the Talos cluster, which shouldn't be under the things that hold its own state. Gateways in a VM: more to
maintain for one daemon. MinIO or Garage on their own disks: a second storage system, without Ceph's replication and scrubbing.

**Trade-offs:** Unsupported by Proxmox, so a Proxmox or Ceph upgrade may need the role adjusted (the systemd drop-in copies
the packaged `ExecStart`). There is no shared S3 address yet; clients name one node. Proxmox staff advise against RGW on
MON/OSD nodes; in a three-node lab there are no other nodes.

## Run the stateful Docker hosts on Ubuntu

- **Decided:** 2026-12-10 · **Confidence:** confirmed

**Why:** komodo and nextcloud-aio are two long-lived hosts with state, configured by the existing Ansible roles
(`common`, `docker_data_disk`, `komodo`, `cephfs_client`) and changed in place. They need Linux 7.0+ so their kernel
CephFS mounts can use aes256k cephx keys, and Ubuntu 26.04 has it. Fedora CoreOS fits machines that are rebuilt to
change them: its Ignition config applies only on first boot, so every host change would mean rebuilding the VM and
moving its data disk, and every role would have to be rewritten as Butane. The rule of thumb is pets on Ubuntu with
Ansible, interchangeable nodes (such as k3s) as candidates for CoreOS.

**Alternatives:** Fedora CoreOS (chosen on 2026-12-09, then reversed). Debian (lean, but its 6.12 kernel can't read
aes256k keys). openSUSE MicroOS (ceph-common too old). Flatcar (no channel had a 7.0 kernel).

**Trade-offs:** Ubuntu is heavier than the owner would like and isn't immutable; the base roles can trim it (start from
the minimal cloud image, remove snapd). Its ceph-common was still 20.2.0 in 26.04 at the time, too old for aes256k, so
until 20.2.4 is in -updates the mount passes the key straight to the kernel with `secret=` instead of using
`mount.ceph`.

**Previously:** Run the Docker hosts on Fedora CoreOS (2026-12-09): the owner wanted an immutable OS for container-only
hosts, and CoreOS stable had a 7.x kernel, Docker in the image and atomic updates with rollback. Reversed once the
`fcos-test` VM showed what changing a host would take (`butane/README.md`).
