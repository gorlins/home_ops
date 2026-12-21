---
type: Inventory
title: Nodes
description: Every machine in the Talos and k3s clusters, with IPs, roles, disks and boot settings.
tags: [inventory, hardware, network]
generated: { by: "process:claude-code", at: "2026-12-13T23:58:49Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T03:34:08Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-11-30T03:42:24Z" }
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

What each machine is, for planning: model, CPU and the x86-64 level it allows, installed memory and slots, disks and
NICs. Collected from the hosts on 2026-12-13 (`lscpu`, `free`, `lsblk`, `lspci`), except where noted. Leave out anything
that changes often (firmware, load, free space). Which disks are Ceph OSDs is Ceph's to say, not this page's.

| Machine | Model | CPU | Memory | Disks | Network |
|---|---|---|---|---|---|
| `pve-1` | Dell PowerEdge R720 (2U), 16 × 2.5" bays | 2 × Xeon E5-2640 v2 (Ivy Bridge-EP), 8C/16T each = 16C/32T; no AVX2, so **x86-64-v2** | 64 GB DDR3 (24 DIMM slots) | 6 × 2.5" SSD (one 960 GB SAS, five 0.5–1 TB SATA) + 500 GB NVMe | 2 × 10 GbE SFP+ (Intel 82599ES), 2 × 1 GbE (I350) |
| `pve-2` | Dell PowerEdge R630 (1U), 8 × 2.5" bays | 2 × Xeon E5-2640 v3 (Haswell-EP), 8C/16T each = 16C/32T; **x86-64-v3** | 64 GB DDR4 (24 DIMM slots) | 6 × 2.5" SSD (one 960 GB SAS, five 0.5–1 TB SATA) + 500 GB NVMe | 2 × 10 GbE SFP+ (82599ES), 2 × 1 GbE (I350) |
| `pve-3` | Dell PowerEdge R630 (1U), 8 × 2.5" bays | 2 × Xeon E5-2660 v3 (Haswell-EP), 10C/20T each = 20C/40T; **x86-64-v3** | 128 GB DDR4 (24 DIMM slots) | 6 × 2.5" SSD (one 960 GB SAS, five 0.5–1 TB SATA) + 512 GB NVMe | 2 × 10 GbE SFP+ (82599ES), 2 × 1 GbE (I350) |
| Optiplex 7040 | Dell Optiplex 7040 tower | Core i5-6500 (Skylake), 4C/4T, 65 W, HD 530 iGPU; x86-64-v3 | 40 GB DDR4 (2 × 16 GB + 2 × 4 GB, all 4 DIMM slots used) | 500 GB NVMe, 120 GB and 250 GB SATA SSDs | Holds the dual Coral Edge TPU PCIe card |
| Optiplex 7050 Micro | Dell Optiplex 7050 Micro, the 65 W variant (130 W adapter, blower heatsink) | Core i5-7600 (Kaby Lake), 4C/4T, 65 W, HD 630 iGPU; x86-64-v3 | 8 GB DDR4-2400 (1 × 8 GB, 2 SO-DIMM slots) | Shipped with a 256 GB 2.5" SATA SSD; also has an M.2 slot (current disks to collect) | Intel 1 GbE; discrete TPM |
| Mac mini | Apple Mac mini 2018 (Macmini8,1) | Core i5-8500B (Coffee Lake), 6C/6T; x86-64-v3 | 32 GB DDR4 SO-DIMM (2 slots) | 1 TB Apple NVMe behind the T2, nothing else internal | 4 × Thunderbolt 3 |
| Raspberry Pi 4 | Raspberry Pi 4 Model B | 4 × Cortex-A72, **arm64** | Soldered (size to confirm) | microSD or USB | |
| `vault` | Protectli Vault FW4B | Celeron J3160 (Braswell), 4C/4T | 8 GB | 512 GB SATA SSD + 2 TB USB SSD (Samsung T5) | 4 × 1 GbE (I210) |

How the Proxmox nodes' disks are used (owner, 2026-12-13): on each node the two 500 GB SATA SSDs are a ZFS mirror for
the boot disk and local VM storage; the 1 TB-class SSDs are all Ceph OSDs; the NVMe holds the VMs tied to that node (its
Talos and `uk3s` VMs) and has also worked well passed through by PCI to a Talos worker as Longhorn or local-path storage.

The Optiplex 7040 has four SATA bays and one M.2 NVMe slot on the motherboard (no NVMe PCIe card), so two SATA bays are free.

The 7040's CPU, memory and disks are from `talosctl get processors`, `memorymodules` and `disks`. The 7050 Micro row is from Dell's
factory configuration for its service tag; it was off when the hosts were queried.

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
