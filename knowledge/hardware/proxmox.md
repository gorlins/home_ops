---
type: Platform Component
title: Proxmox
description: The Proxmox VE cluster, its Ceph storage, and the Terraform-built VM templates.
tags: [proxmox, ceph, terraform, iac]
generated: { by: "process:claude-code", at: "2026-12-09T03:10:00Z" }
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
---

# Current state

- Nodes are named `pve-*`. VM templates are built on `pve-3`.
- Datastores: `local-lvm` (one per node), `cephy` (Ceph RBD, shared), `cephfs` (ISOs and snippets).
- The Ceph manager metrics endpoints are 10.10.10.63, .64 and .72 (port 9283). These are the Ceph hosts.
- The cluster VMs use the `cluster` bridge.
- Templates are defined in [`proxmox.tf`](../../proxmox.tf): Ubuntu 20/22/24/26 LTS, Debian 12/13, openSUSE MicroOS.
  A cloud-init vendor snippet installs `qemu-guest-agent`.
- Fedora CoreOS VMs are defined in [`coreos.tf`](../../coreos.tf). Their config is a Butane template in [`butane/`](../../butane),
  turned into Ignition by Terraform and passed as cloud-init vendor data. Only a throwaway `fcos-test` VM exists so far.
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

## Run the Docker hosts on Fedora CoreOS

- **Decided:** 2026-12-09 · **Confidence:** confirmed

**Why:** The komodo and nextcloud-aio VMs only run containers, and the owner wants an immutable OS for them rather than
a general-purpose distribution. They also need Linux 7.0+ so their kernel CephFS mounts can use aes256k cephx keys.
Fedora CoreOS stable has a 7.x kernel and Docker in the image, updates atomically with rollback, and has an official
Proxmox image.

**Alternatives:** Ubuntu 26.04 (works with the existing Ansible roles, but heavier, and its ceph-common was too old for
aes256k at the time). openSUSE MicroOS (rolling release, Docker not in the image). Flatcar (no channel had a 7.0 kernel).

**Trade-offs:** CoreOS has no `mount.ceph`, so CephFS is mounted by passing the key straight to the kernel, which
`fcos-test` checks first (see [`butane/README.md`](../../butane/README.md)). Ignition only applies on first boot, so
OS-level changes mean rebuilding the VM. Ansible doesn't manage these hosts.
