---
title: Inventory
date: 2026-11-29
tags: [inventory, hardware, network]
confidence: inferred
---

# Inventory

The source of truth is [`talos/talconfig.yaml`](../talos/talconfig.yaml). This page
adds context the config can't hold. Update both together.

## Talos cluster `kubernetes`

Versions: [`talos/talenv.yaml`](../talos/talenv.yaml) (Renovate-managed).
API endpoint: `https://10.10.10.8:6443` (Talos VIP shared by the control planes).

| Host | IP | Role | Runs on | Secure Boot | Schematic |
|------|----|------|---------|-------------|-----------|
| talos-c1 | 10.10.10.106 | control plane | Proxmox VM | yes | `proxmox_vm` |
| talos-c2 | 10.10.10.109 | control plane | Proxmox VM | yes | `proxmox_vm` |
| talos-c3 | 10.10.10.101 | control plane | Proxmox VM | yes | `proxmox_vm` |
| talos-w1 | 10.10.10.118 | worker | Proxmox VM | yes | `proxmox_vm` |
| talos-w2 | 10.10.10.119 | worker | Proxmox VM | yes | `proxmox_vm` |
| talos-w3 | 10.10.10.112 | worker | Proxmox VM | yes | `proxmox_vm` |
| talos-opti | 10.10.10.70 | worker | bare metal Dell Optiplex (Intel iGPU, Broadcom NIC) | no | `opti` |

- Workers get a `data` user volume (50–400 GB, any non-system disk), mounted at
  `/var/mnt/data`. `local-path` provisions into `/var/mnt/data/local-path-storage`.
- Every worker has a second NIC stanza for a 10.10.11.0/24 MTU-9000 storage
  network, commented out (see [open questions](./open-questions.md)).
- Pod CIDR `10.42.0.0/16`, service CIDR `10.43.0.0/16`.
- A Raspberry Pi schematic (`talos/schematics/rpi.yaml`) exists but no Pi is in the cluster.

## Proxmox

- Nodes are named `pve-*`; VM templates are built on `pve-3`.
- Datastores: `local-lvm` (per node), `cephy` (Ceph RBD, shared), `cephfs` (ISOs, snippets).
- Ceph manager / metrics endpoints: 10.10.10.63, .64, .72 (port 9283). These are
  probably the Proxmox Ceph hosts.
- VM bridge for the cluster: `cluster`.
- Templates (see [`proxmox.tf`](../proxmox.tf)): Ubuntu 20/22/24/26 LTS, Debian 12/13, openSUSE MicroOS.

## External services

| Service | Used for |
|---------|----------|
| Cloudflare | DNS for `${SECRET_DOMAIN}`, tunnel for public ingress, DNS-01 for certs |
| Backblaze B2 (`us-west-000`) | Off-site backups: CNPG (`/cnpg`) and Longhorn (`/longhorn`) |
| HCP Terraform (org `soybagel`, workspace `local`) | Terraform state |
| GitHub | This repo, Flux source, Renovate, CI |

## Legacy / not in service

- k3s on MicroOS (`uk3s-1..3`, `mini`, kube-vip 10.10.10.88), managed by Ansible
  (`inventory.yml`, `playbooks/k3s`, `roles/`, `clusters/k3s`). Replaced by Talos; see
  [ADR-0002](./decisions/0002-talos-on-proxmox.md).
- `mini` appears to be an Apple-silicon/Intel Mac mini (Apple NVMe in `host_vars`).
