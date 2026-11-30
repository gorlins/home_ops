---
type: Platform Component
title: Cilium
description: Cilium as the CNI in both clusters, replacing kube-proxy, with L2-announced LoadBalancer IPs.
tags: [network, cni, cilium]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: talos-cilium-patch
    resource: https://github.com/gorlins/home_ops/blob/main/talos/patches/global/cilium.yaml
  - id: cilium-values
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/kube-system/cilium/app/helmrelease.yaml
  - id: cilium-pools
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/kube-system/cilium/app/networks.yaml
---

# Current state

- The Talos CNI and kube-proxy are disabled ([patch](https://github.com/gorlins/home_ops/blob/main/talos/patches/global/cilium.yaml)). Cilium runs with
  `kubeProxyReplacement: true` and eBPF host routing.
- LoadBalancer IPs come from a `CiliumLoadBalancerIPPool` and are announced on the LAN with a `CiliumL2AnnouncementPolicy`.
- Talos `hostDNS` is on, but `forwardKubeDNSToHost: false` because forwarding is incompatible with Cilium's BPF masquerade.
- The k3s cluster also runs Cilium, with k3s's flannel, kube-proxy and servicelb disabled.

# Decisions

## Use Cilium instead of Flannel + MetalLB

- **Confidence:** inferred

**Why:** One component handles the CNI, service load balancing and network policy.

**Previously:** MetalLB (`archived/metallb`).

**Alternatives:** Multus for a second storage NIC was tried and archived (`archived/multus`).

**Trade-offs:** Cilium has to be installed before anything else. It's in the helmfile bootstrap.
