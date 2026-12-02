---
type: Network
title: LAN and VLANs
description: The home network's segments, what lives on each, and the isolation they're meant to provide.
tags: [network, vlan, lan, security]
status: draft
generated: { by: "process:claude-code", at: "2026-12-02T19:00:00Z" }
sources:
  - id: talconfig
    resource: ../../talos/talconfig.yaml
  - id: proxmox-tf
    resource: ../../proxmox.tf
  - id: cilium-talos
    resource: ../../kubernetes/apps/kube-system/cilium/app/networks.yaml
  - id: cilium-k3s
    resource: ../../clusters/infra/kube-system/cilium/network.yaml
---

# This page is public

Record segments and their intended isolation here. Keep firewall rules, port forwards, router and switch models and firmware,
and any confirmed gap between intent and reality in private notes (see [Exposure and threat model](../security/exposure.md)).

# Segments in the repo's config

| Segment | Proxmox bridge | Used for | Source |
|---------|----------------|----------|--------|
| 10.10.10.0/24 | `cluster` | Cluster nodes, Proxmox and Ceph hosts, the API VIPs (.8, .88), LoadBalancer IPs, Docker VMs | [`talconfig.yaml`](../../talos/talconfig.yaml), [`proxmox.tf`](../../proxmox.tf) |
| 10.10.11.0/24, MTU 9000 | — | Proxmox Ceph network. The Talos side is commented out (see [Cilium](cilium.md)) | `talconfig.yaml` |
| (home network) | `home` | The NAS VM `alexandria` has a second NIC here | [`proxmox.tf`](../../proxmox.tf) |

LoadBalancer pools: Talos uses 10.10.10.0/24 (pinned IPs .2, .3, .4, .6). k3s uses 10.10.10.160/27.
Cilium answers ARP for them (L2 announcements), so they share a broadcast domain with the nodes.

Observations from config:

- Nodes, the Proxmox and Ceph hosts, Docker VMs and LoadBalancer IPs share 10.10.10.0/24, so the config shows no separate management segment.
- The Talos pool covers the whole /24, so it can overlap with DHCP or static hosts unless the router reserves those ranges.
- `alexandria` is dual-homed (`cluster` and `home`). It must not route between them.

# Intended isolation

| Segment | Members | May reach |
|---------|---------|-----------|
| Management | Proxmox UI/API, Talos and Kubernetes APIs, Ceph, Omni, out-of-band management | Reached only from admin devices |
| Cluster / servers | Nodes, LoadBalancer IPs, Docker VMs | The internet (outbound), the storage network |
| Home | Family devices | The internal gateway and DNS, and named app ports |
| IoT / guest | Untrusted devices | The internet only |
| Storage | Ceph replication | Nodes only, not routed |

# Decisions

None recorded yet.
