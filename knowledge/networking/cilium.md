---
type: Platform Component
title: Cilium
description: Cilium as the CNI in both clusters, replacing kube-proxy, with L2-announced LoadBalancer IPs.
tags: [network, cni, cilium]
generated: { by: "process:claude-code", at: "2026-12-12T05:22:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-11-30T03:31:21Z" }
sources:
  - id: talos-cilium-patch
    resource: ../../talos/patches/global/cilium.yaml
  - id: cilium-values
    resource: ../../kubernetes/apps/kube-system/cilium/helmrelease.yaml
  - id: cilium-pools
    resource: ../../kubernetes/apps/kube-system/cilium/networks.yaml
---

# Current state

- The Talos CNI and kube-proxy are disabled ([patch](../../talos/patches/global/cilium.yaml)). Cilium runs with
  `kubeProxyReplacement: true` and eBPF host routing.
- LoadBalancer IPs come from a `CiliumLoadBalancerIPPool` and are announced on the LAN with a `CiliumL2AnnouncementPolicy`.
- Talos `hostDNS` is on, but `forwardKubeDNSToHost: false` because forwarding is incompatible with Cilium's BPF masquerade.
- The k3s cluster also runs Cilium, with k3s's flannel, kube-proxy and servicelb disabled.
- Hubble (relay and UI) is on in both clusters. Its mTLS certs come from the chart's `cronJob` method: a
  `hubble-generate-certs` Job at install and a CronJob that regenerates them every four months (`0 0 1 */4 *`),
  each valid for 365 days.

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

## Rotate Hubble TLS certs with Cilium's certgen CronJob

- **Confidence:** inferred

**Why:** The chart's default `helm` method looks up the existing `hubble-server-certs` and `cilium-ca` secrets and
reuses them on every upgrade, so the certs never renew. They expired on 2026-10-05, a year after install, which broke
`hubble-relay` and failed the Cilium HelmRelease. The `cronJob` method runs `cilium-certgen` in-cluster on a schedule
and needs nothing else installed.

**Previously:** Chart default (`helm` method), with no renewal.

**Alternatives considered:**
- `certmanager` method: renews properly, but needs a self-signed CA `ClusterIssuer` chain, and on Talos Cilium is
  installed by the helmfile bootstrap before cert-manager and its CRDs exist, so bootstrap would need a values override.

**Trade-offs:**
- certgen reuses the `cilium-ca` secret and refuses to issue leaves that outlive the CA
  (`enforceCAValidityThroughoutLeavesDuration`). When the CA gets within a year of expiry the Job fails loudly;
  delete `cilium-ca` and re-run the Job to rotate it.
- The certgen Job isn't on the host network, so at bootstrap it only completes once Cilium is up.
