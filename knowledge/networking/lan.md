---
type: Network
title: LAN and VLANs
description: The home network's VLANs, what lives on each, and the isolation they're meant to provide.
tags: [network, vlan, lan, security]
status: draft
generated: { by: "process:claude-code", at: "2026-12-12T05:22:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
sources:
  - id: talconfig
    resource: ../../talos/talconfig.yaml
  - id: proxmox-tf
    resource: ../../proxmox.tf
  - id: cilium-talos
    resource: ../../kubernetes/apps/kube-system/cilium/networks.yaml
  - id: cilium-k3s
    resource: ../../clusters/infra/kube-system/cilium/network.yaml
---

# This page is public

Record VLANs, subnets and their intended isolation here. VLAN IDs and private (RFC 1918) subnets are fine to publish:
they aren't reachable from the internet, and they only help someone already plugged into the network. Hardware models are fine to record.
Keep firewall rules, port forwards, firmware versions and patch state, and any confirmed gap between intent and reality in draft security advisories
(see rule 5 in [Conventions](../conventions.md)).

# VLANs

The network config lives in the router's controller, not in this repo. This table is a copy, as of 2026-12-03.

| VLAN | ID | Subnet | Routed by | Used for |
|------|----|--------|-----------|----------|
| Default | 1 | 192.168.1.0/24 | Gateway (Gateway Lite) | **Management**: Proxmox hosts, UniFi devices and other management interfaces. Wired only (router and some switches), no Wi-Fi |
| Home | 20 | 192.168.20.0/24 | Gateway | Family devices (Proxmox `home` bridge) |
| Things | 99 | 10.10.99.0/24 | Gateway | IoT |
| SoyGuest | 42 | 10.10.42.0/24 | Gateway | Guest Wi-Fi |
| iDRAC | 222 | 192.168.222.0/24 | Gateway | Out-of-band server management |
| DMZ | 666 | 10.66.6.0/24 | Gateway | Unused for now |
| corosync | 101 | 10.101.0.0/24 | Gateway | Proxmox cluster heartbeat |
| Cluster Public | 1010 | 10.10.10.0/24 | Core switch (USW Pro 24, L3) | Cluster nodes and VMs (Proxmox `cluster` bridge), API VIPs (.8, .88), LoadBalancer IPs, and the **Ceph public network** (.63/.64/.72), where storage clients reach Ceph |
| Cluster Storage | 1011 | 10.10.11.0/24 | Core switch (USW Pro 24, L3) | **Private storage backend**: Ceph OSD replication, and possibly Longhorn replication later. MTU 9000. Not for storage clients. The Talos side is commented out (see [Cilium](cilium.md)) |
| Inter-VLAN routing | 4040 | 10.255.253.0/24 | Gateway ↔ core switch | Transit link between the switch-routed VLANs and the gateway |

The NAS VM `alexandria` has NICs on both the `cluster` (1010) and `home` (20) bridges, so it sits on both Cluster Public and Home.

## Proxmox host networking

Each Proxmox host has three NICs:

| NIC | Network | Carries |
|-----|---------|---------|
| 1 GbE | corosync (101) | Proxmox cluster heartbeat only, kept off the busy links |
| 10 GbE SFP+ | Default (1), as the parent for the VM bridges | Host management (untagged), plus tagged VM traffic: `cluster` (1010), `home` (20) |
| 10 GbE SFP+ | Cluster Storage (1011) | Ceph replication |

Because the VM bridges share a parent with management, **every VM NIC must be tagged**. An untagged VM NIC would land on Default, next to the Proxmox UI.

## Addressing

- **Same last octet for the same machine** on every subnet it has an address on.
- **A VM's last octet matches its Proxmox VM ID** where possible (e.g. `talos-w3` is 10.10.10.112 and VM 112).
- **Low addresses are static and high ones are DHCP**, split by hand on each VLAN.

LoadBalancer pools are carved from Cluster Public. Talos's pool is the whole of 10.10.10.0/24, but its pinned IPs (.2, .3, .4, .6) sit in the
static range. k3s uses 10.10.10.160/27. Cilium answers ARP for them (L2 announcements), so they share a broadcast domain with the nodes.
A new LoadBalancer IP must be pinned to a free static address so it can't collide with a DHCP lease.

# Intended isolation

| Segment | Should reach | Reached from |
|---------|--------------|--------------|
| Default (management) | Everything it administers | Admin devices only |
| iDRAC, corosync | Nothing else | Management only; corosync ideally from the Proxmox hosts alone |
| Cluster Public | The internet (outbound) | Home: the internal gateway (10.10.10.3), DNS (10.10.10.2) and named app ports only. Management: everything |
| Cluster Storage | Nothing else | Ceph hosts (OSDs) only, and Longhorn or Rook nodes if they get storage NICs. Clients use Cluster Public |
| Home | The internet, Cluster Public's app endpoints | — |
| Things, SoyGuest | The internet only | — |
| DMZ | The internet only | — (a natural home for hosts that run a public tunnel connector, e.g. the Compose stacks' cloudflared) |

# Decisions

## Separate VLANs per trust level, with the cluster on its own L3 segment

- **Decided:** before 2026 (approx) · **Confidence:** inferred

**Why:** Family, IoT and guest devices are kept apart from the servers. The cluster VLANs are routed by the core switch,
so cluster traffic doesn't hairpin through the gateway. Ceph clients sit on Cluster Public alongside the Ceph public network, so storage
traffic never crosses the router, while OSD replication stays on its own jumbo-frame network. Corosync and Ceph get their own NICs so heavy VM or storage traffic
can't starve the cluster heartbeat.

**Trade-offs:** Traffic between switch-routed VLANs doesn't pass the gateway's firewall, so isolation between Cluster Public and
Cluster Storage depends on the switch's ACLs.
