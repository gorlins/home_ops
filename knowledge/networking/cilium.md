---
type: Platform Component
title: Cilium
description: Cilium as the CNI in both clusters, replacing kube-proxy, with L2-announced LoadBalancer IPs.
tags: [network, cni, cilium]
generated: { by: "process:claude-code", at: "2026-11-30T03:30:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:31:21Z" }
sources:
  - id: talos-cilium-patch
    resource: ../../talos/patches/global/cilium.yaml
  - id: cilium-values
    resource: ../../kubernetes/apps/kube-system/cilium/app/helmrelease.yaml
  - id: cilium-pools
    resource: ../../kubernetes/apps/kube-system/cilium/app/networks.yaml
---

# Current state

- The Talos CNI and kube-proxy are disabled ([patch](../../talos/patches/global/cilium.yaml)). Cilium runs with
  `kubeProxyReplacement: true` and eBPF host routing.
- LoadBalancer IPs come from a `CiliumLoadBalancerIPPool` and are announced on the LAN with a `CiliumL2AnnouncementPolicy`.
- Talos `hostDNS` is on, but `forwardKubeDNSToHost: false` because forwarding is incompatible with Cilium's BPF masquerade.
- The k3s cluster also runs Cilium, with k3s's flannel, kube-proxy and servicelb disabled.

# Decisions

## Use Cilium as the CNI and load balancer

- **Confidence:** confirmed

**Why:** It's the recommended setup for Talos. One component handles the CNI, service load balancing and network policy.

MetalLB (`archived/metallb`) was only an experiment and was never used in earnest.

**Trade-offs:**
- Cilium has to be installed before anything else. It's in the helmfile bootstrap.
- **No dedicated storage network.** I tried Multus (`archived/multus`) to give Longhorn/Rook a second NIC on the
  storage network (10.10.11.0/24, MTU 9000) and couldn't get it working on Talos. Cilium doesn't bundle the
  extra CNI plugins Multus needs (e.g. `macvlan`). This is what blocks in-cluster Rook (see [Storage classes](../storage/storage-classes.md)).
