---
type: Network
title: LAN and VLANs
description: The home network's segments, what lives on each, and how they are meant to be isolated. Mostly questions until the router config is documented.
tags: [network, vlan, lan, security]
status: draft
generated: { by: "process:claude-code", at: "2026-12-02T18:00:00Z" }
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

# What the repo shows

The router and switch config isn't in the repo, so this is what can be inferred from the cluster config.

| Segment | Proxmox bridge | Used for | Source |
|---------|----------------|----------|--------|
| 10.10.10.0/24 | `cluster` | All nodes (Talos, k3s, Proxmox, Ceph hosts .63/.64/.72), the API VIPs (.8, .88), every LoadBalancer IP, Docker VMs (Komodo, NAS) | [`talconfig.yaml`](../../talos/talconfig.yaml), [`proxmox.tf`](../../proxmox.tf) |
| 10.10.11.0/24, MTU 9000 | ? | Proxmox Ceph network. The Talos side is commented out (see [Cilium](cilium.md)) | `talconfig.yaml` |
| ? | `home` | Only the NAS VM `alexandria` has a NIC here, so it is **dual-homed** between `cluster` and `home` | [`proxmox.tf`](../../proxmox.tf) |

LoadBalancer pools: Talos uses the **whole** 10.10.10.0/24 (pinned IPs .2, .3, .4, .6). k3s uses 10.10.10.160/27.
Cilium answers ARP for these (L2 announcements), so they share a broadcast domain with the nodes.

# Target, to confirm

Assuming `cluster` and `home` are separate VLANs:

| Segment | Members | May reach |
|---------|---------|-----------|
| Management | Proxmox UI/API, Talos and Kubernetes APIs, Ceph, Omni, IPMI/iDRAC if any | Only from admin devices |
| Cluster / servers (`cluster`) | Nodes, LoadBalancer IPs, Docker VMs | The internet (outbound), the storage network |
| Home (`home`) | Family devices | The internal gateway (10.10.10.3), DNS (10.10.10.2), and named app ports only |
| IoT / guest | Untrusted devices | The internet only |
| Storage | Ceph replication | Nodes only, not routed |

Today, management and cluster appear to be **the same /24**. Moving the Proxmox hosts' and Talos nodes' API ports off the
network that LoadBalancer IPs and Docker VMs share would make the Talos PKI and the Proxmox token useless to an attacker
on a compromised VM or pod. See [Exposure and threat model](../security/exposure.md).

# Decisions

None recorded yet. See the LAN questions in [open questions](../open-questions.md).
