---
type: Inventory
title: Nodes
description: Every machine in the Talos and k3s clusters, with IPs, roles, disks and boot settings.
tags: [inventory, hardware, network]
generated: { by: "process:claude-code", at: "2026-12-13T23:37:49Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:42:24Z" }
sources:
  - id: talconfig
    resource: ../../talos/talconfig.yaml
  - id: talenv
    resource: ../../talos/talenv.yaml
  - id: ansible-inventory
    resource: ../../ansible/inventory
  - id: host-vars
    resource: ../../ansible/inventory/host_vars
---

# Nodes

[`talos/talconfig.yaml`](../../talos/talconfig.yaml) is the source of truth for the Talos cluster only.
For everything else, the Ansible inventory in [`ansible/inventory/`](../../ansible/inventory) lists bare metal by hand
and reads Proxmox VMs from the Proxmox API (see [Ansible](ansible.md)); Terraform ([`proxmox.tf`](../../proxmox.tf)) builds and tags the VMs.
This page adds context the config can't hold. Update both together.

## Bare metal

Every physical machine and the platform it runs directly. VMs are placed by Proxmox HA and aren't tied to a machine.
A proposed end state is in [Proposed: Talos clusters managed by Omni from a small management cluster](../decisions/2026-12-13-kubernetes-platform-and-hardware.md).

| Machine | Runs directly | Notes |
|---|---|---|
| `pve-1` | Proxmox VE + Ceph | |
| `pve-2` | Proxmox VE + Ceph | |
| `pve-3` | Proxmox VE + Ceph | Builds the VM templates; preferred holder of the Proxmox VIP |
| Dell Optiplex 7040 | Talos (`talos-opti`, worker in `kubernetes`) | Intel iGPU and a dual Coral Edge TPU PCIe card, unused. Was a Proxmox node as `pve-opti` |
| Dell Optiplex 7050 Micro | openSUSE MicroOS + k3s | Hostname to confirm; not in the Ansible inventory |
| Mac mini (2018, T2) | openSUSE MicroOS + k3s (`mini`) | Talos doesn't boot on it |
| Raspberry Pi 4 | Nothing (spare) | |
| `vault` (Protectli Vault) | Proxmox Backup Server | |

### Hardware

What each machine is, for planning: model, CPU generation and the instruction-set level it allows, memory and disk
capacity. Exact CPUs, installed RAM and disks are to be filled in from the hosts (owner, 2026-12-13); the rest follows
from the model. Leave out anything that changes often (firmware, load, free space).

| Machine | Model | CPU | Memory | Storage | Network / other |
|---|---|---|---|---|---|
| `pve-1` | Dell PowerEdge R720 (2U), 16 × 2.5" bays | 2 sockets, Xeon E5-2600 or E5-2600 v2 (Sandy/Ivy Bridge-EP); no AVX2, so **x86-64-v2** | DDR3, 24 DIMM slots | 16 × 2.5" SAS/SATA | Why the `racks_v3` HA rule in [`proxmox.tf`](../../proxmox.tf) keeps v3-only VMs off it |
| `pve-2`, `pve-3` | Dell PowerEdge R630 (1U), 8 × 2.5" bays | 2 sockets, Xeon E5-2600 v3 or v4 (Haswell/Broadwell-EP); **x86-64-v3** | DDR4, 24 DIMM slots | 8 × 2.5" SAS/SATA | |
| Optiplex 7040 | Dell Optiplex 7040 tower | 6th-gen Core (Skylake), Intel HD Graphics iGPU; x86-64-v3 | DDR4, 4 DIMM slots | | Holds the dual Coral Edge TPU PCIe card |
| Optiplex 7050 Micro | Dell Optiplex 7050 Micro | 6th/7th-gen Core, T-series (35 W), iGPU; x86-64-v3 | DDR4 SO-DIMM, 2 slots | 1 × M.2 NVMe + 1 × 2.5" SATA | |
| Mac mini | Apple Mac mini 2018 (Macmini8,1) | 8th-gen Core (Coffee Lake); x86-64-v3 | DDR4 SO-DIMM, 2 slots | Internal Apple NVMe behind the T2 only (`nvme-APPLE_SSD_AP1024M`, 1 TB) | 4 × Thunderbolt 3 |
| Raspberry Pi 4 | Raspberry Pi 4 Model B | 4 × Cortex-A72, **arm64** | Soldered | microSD or USB | |
| `vault` | Protectli Vault | | | | |

## Talos cluster `kubernetes`

Versions are in [`talos/talenv.yaml`](../../talos/talenv.yaml) and managed by Renovate.
API endpoint: `https://10.10.10.8:6443`, a Talos VIP shared by the control planes.

| Host | IP | Role | Runs on | Secure Boot | Image schematic |
|------|----|------|---------|-------------|-----------------|
| talos-c1 | 10.10.10.106 | control plane | Proxmox VM | yes | `proxmox_vm` |
| talos-c2 | 10.10.10.109 | control plane | Proxmox VM | yes | `proxmox_vm` |
| talos-c3 | 10.10.10.101 | control plane | Proxmox VM | yes | `proxmox_vm` |
| talos-w1 | 10.10.10.118 | worker | Proxmox VM | yes | `proxmox_vm` |
| talos-w2 | 10.10.10.119 | worker | Proxmox VM | yes | `proxmox_vm` |
| talos-w3 | 10.10.10.112 | worker | Proxmox VM | yes | `proxmox_vm` |
| talos-opti | 10.10.10.70 | worker | Bare-metal Dell Optiplex (Intel iGPU, Broadcom NIC) | no | `opti` |

- Workers get a `data` user volume (50–400 GB, on any non-system disk), mounted at
  `/var/mnt/data`. `local-path` provisions volumes into `/var/mnt/data/local-path-storage`.
- Each worker has a second NIC entry for a 10.10.11.0/24 MTU-9000 storage network.
  All of them are commented out. See [open questions](../open-questions.md).
- Pod CIDR `10.42.0.0/16`, service CIDR `10.43.0.0/16`.
- There's a Raspberry Pi image schematic (`talos/schematics/rpi.yaml`), but no Pi is in the cluster.

## k3s cluster

| Host | Role | OS | Notes |
|------|------|----|-------|
| uk3s-1, uk3s-2, uk3s-3 | server | openSUSE MicroOS | Proxmox VMs from the `microos` template |
| mini | server | openSUSE MicroOS | Mac mini with an Apple NVMe. Partitions 4 and 5 are set aside for local-path and Longhorn |

- k3s version `v1.37.1+k3s1`. API VIP `10.10.10.88` via kube-vip.
- k3s's bundled flannel, servicelb, network policy, kube-proxy and Traefik are disabled; Cilium is used instead.

See [k3s cluster](../clusters/k3s-cluster.md).
