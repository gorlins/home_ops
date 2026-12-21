---
type: Platform Component
title: Proxmox
description: The Proxmox VE cluster, its Ceph storage, and the Terraform-built VM templates.
tags: [proxmox, ceph, terraform, iac]
generated: { by: "process:claude-code", at: "2026-12-21T02:48:51Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T02:50:57Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-11-30T03:42:24Z" }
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
  It is served at `https://ceph.<domain>` by nginx on each node, beside the Proxmox UI, with the node's Proxmox
  (ACME) certificate. nginx tries every mgr and skips the standbys, which answer 503
  ([`ceph-dashboard.conf`](../../ansible/roles/pve_ceph/templates/ceph-dashboard.conf)). It reads metrics and alerts from
  the Talos cluster's Prometheus and Alertmanager and embeds its Grafana ([Monitoring](../observability/monitoring.md)).
- `pve.<domain>` (A record) and `ceph.<domain>` (CNAME to it) point at a virtual IP on the LAN bridge `vmbr0` that
  keepalived floats across the nodes ([`vip.yml`](../../ansible/roles/pve/tasks/vip.yml), address in
  [`group_vars/proxmox.yml`](../../ansible/inventory/group_vars/proxmox.yml)). `pve-3`, the newest and largest node,
  has the highest priority, then `pve-2`; the preferred node takes the VIP back a minute after it is healthy again. Every node's ACME
  certificate carries both shared names besides its own `pve-N`/`ceph-N`, ordered through the Cloudflare DNS plugin,
  so whichever node holds the VIP presents a valid certificate. The `pve` role sets the domains through the API with
  `community.proxmox.proxmox_acme_certificate` ([`acme.yml`](../../ansible/roles/pve/tasks/acme.yml)), using a
  Ansible's one Proxmox API token (`ansible/README.md`). The owner wants Proxmox configured with `community.proxmox`
  modules, not raw `pvenode` commands; where no module exists, the steps are documented instead.
- The cluster VMs use the `cluster` bridge.
- Templates are defined in [`proxmox.tf`](../../proxmox.tf): Ubuntu 20/22/24/26 LTS, Debian 12/13, openSUSE MicroOS.
  A cloud-init vendor snippet installs `qemu-guest-agent`.
- A VM's `import_from` names the image a rebuild would start from. Terraform ignores changes to it, so a VM upgraded
  in place is never replaced by an image bump; see the steps below.
- [`coreos.tf`](../../coreos.tf) can build a Fedora CoreOS image and a test VM, configured from a Butane template in
  [`butane/`](../../butane) that Terraform turns into Ignition and passes as cloud-init vendor data. It is switched off
  (`fcos_enabled = false`) and kept for a possible move of the k3s nodes; what it taught is in `butane/README.md`.
- **S3 (Ceph RGW)** runs on every Proxmox node, set up by the `pve_ceph` Ansible role
  ([`ansible/roles/pve_ceph/README.md`](../../ansible/roles/pve_ceph/README.md)): one radosgw per node on localhost, served over
  TLS by the node's nginx on port 7443 (`https://ceph.<domain>:7443` through the VIP). The role
  configures RGW only; S3 users and buckets are made by hand or by other roles.
- Terraform state lives in HCP Terraform (org `soybagel`, workspace `local`). Secrets come from SOPS (see [Secrets](../gitops/secrets.md)).

# Upgrade a VM to a newer Ubuntu release in place

A Terraform-built VM can move to a newer Ubuntu LTS without a rebuild, keeping all its disks
([decision](../decisions/2026-12-18-vm-image-changes-never-replace.md)).

1. Point the VM's `import_from` in [`proxmox.tf`](../../proxmox.tf) at the new release's template image.
   `terraform plan` must show no change to the VM; merge and apply.
2. Back up or snapshot the VM in Proxmox.
3. On the VM: `sudo apt update && sudo apt full-upgrade`, reboot if asked, then `sudo do-release-upgrade`.
   LTS-to-LTS upgrades are offered from the new release's first point release (x.04.1).
4. After the reboot, check `lsb_release -d` and `uname -r`, then run the host's playbook in
   [`ansible/playbooks`](../../ansible/playbooks), which picks up the new release.

# Decisions

- [A new image never replaces a VM; rebuilds are explicit](../decisions/2026-12-18-vm-image-changes-never-replace.md) (2026-12-18)

## Float a keepalived VIP across the Proxmox nodes for the web UIs

- **Decided:** 2026-12-10 · **Confidence:** confirmed

**Why:** Every node already runs nginx in front of the Proxmox UI, the Ceph dashboard and S3, so any node can answer
`pve.<domain>` and `ceph.<domain>`. keepalived (VRRP) puts one address on a node whose nginx answers and moves it when
that node or its nginx fails, with no extra machines. It doesn't depend on Kubernetes, which matters because the
Proxmox UI is most needed when the clusters on top of it are broken.

**Alternatives:** A pair of HAProxy + keepalived load-balancer VMs (the unfinished `haproxy` role in the old private
Ansible repo): more machines to run, and they live on the cluster they front. A Kubernetes ingress: circular, since
the cluster runs on Proxmox. DNS pointing at one node (what it did before): no failover. A second VIP on the `cluster` network for
`ceph.<domain>`: the dashboard is a browser UI used from the LAN, so one address is simpler.

**Trade-offs:** nginx on the VIP holder proxies the Ceph dashboard to the active mgr on another node in plain HTTP
over the Ceph network. Each node orders a certificate with the shared names, so the DNS plugin must keep working, and the role needs the ACME
API token (`ansible/proxmox.sops.yaml`) to manage the certificates.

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
(aes256k), the keyring, the daemon and its settings. What lives in RGW (users, buckets) stays out of this role (owner, 2026-12-11). A gateway on every node means S3 doesn't
depend on one node being up. Settings go in the monitors' config database, because `/etc/pve/ceph.conf` is shared and
overrides it. TLS is done by the nginx the nodes already run for the web UI, with the same certificate.

**Alternatives:** RGW in Kubernetes through Rook's external mode (`cephObjectStores` in `rook-ceph-pve`): it would make S3
depend on the Talos cluster, which shouldn't be under the things that hold its own state. Gateways in a VM: more to
maintain for one daemon. MinIO or Garage on their own disks: a second storage system, without Ceph's replication and scrubbing.

**Trade-offs:** Unsupported by Proxmox, so a Proxmox or Ceph upgrade may need the role adjusted (the systemd drop-in copies
the packaged `ExecStart`). The VIP follows nginx, not radosgw, so a radosgw down on the VIP holder isn't failed over. The dashboard's RGW pages run
`radosgw-admin` as the `ceph` user, so `ceph-mgr` gets the `www-data` group to read Proxmox's `ceph.conf`, and with it the
rest of `/etc/pve` outside `priv/`. Proxmox staff advise against RGW on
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
