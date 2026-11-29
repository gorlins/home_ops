---
id: ADR-0005
title: Cilium as CNI with kube-proxy replacement
status: accepted
date: 2026-11-29
tags: [network, cni, cilium]
confidence: inferred
---

# ADR-0005: Cilium as CNI with kube-proxy replacement

## Context

Talos ships Flannel + kube-proxy by default. The cluster needs LoadBalancer IPs
on the LAN without a separate MetalLB, and good observability.

## Decision

Disable the Talos CNI and kube-proxy (`talos/patches/global/cilium.yaml`) and run
**Cilium** in kube-proxy-replacement mode. Talos `hostDNS` is enabled but
`forwardKubeDNSToHost: false`, because forwarding is incompatible with Cilium's
BPF masquerade.

## Alternatives considered

- **Flannel + kube-proxy + MetalLB**: MetalLB is in `archived/metallb`, so it was
  used before and replaced by Cilium's LB IPAM / L2 announcements. _(inferred)_
- **Multus** for a second storage NIC: tried and archived (`archived/multus`).

## Consequences

- Good: one component for CNI, service LB, and network policy.
- Cost: Cilium has to be bootstrapped before anything else (helmfile).
