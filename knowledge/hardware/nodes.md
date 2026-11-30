---
type: Inventory
title: Nodes
description: Every machine in the Talos and k3s clusters, with IPs, roles, disks and boot settings.
tags: [inventory, hardware, network]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: talconfig
    resource: https://github.com/gorlins/home_ops/blob/main/talos/talconfig.yaml
  - id: talenv
    resource: https://github.com/gorlins/home_ops/blob/main/talos/talenv.yaml
  - id: ansible-inventory
    resource: https://github.com/gorlins/home_ops/blob/main/inventory.yml
  - id: host-vars
    resource: https://github.com/gorlins/home_ops/tree/main/host_vars
---

# Nodes

The source of truth is [`talos/talconfig.yaml`](https://github.com/gorlins/home_ops/blob/main/talos/talconfig.yaml) for the Talos
cluster and [`inventory.yml`](https://github.com/gorlins/home_ops/blob/main/inventory.yml) for the k3s cluster. This page adds
context the config can't hold. Update both together.

## Talos cluster `kubernetes`

Versions are in [`talos/talenv.yaml`](https://github.com/gorlins/home_ops/blob/main/talos/talenv.yaml) and managed by Renovate.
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
| uk3s-1, uk3s-2, uk3s-3 | server | openSUSE MicroOS | Probably Proxmox VMs from the `microos` template (inferred) |
| mini | server | openSUSE MicroOS | Mac mini with an Apple NVMe. Partitions 4 and 5 are set aside for local-path and Longhorn |

- k3s version `v1.37.1+k3s1`. API VIP `10.10.10.88` via kube-vip.
- k3s's bundled flannel, servicelb, network policy, kube-proxy and Traefik are disabled; Cilium is used instead.

See [k3s cluster](../clusters/k3s-cluster.md).
