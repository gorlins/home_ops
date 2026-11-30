---
type: Cluster
title: k3s cluster
description: A second cluster, still being built, running k3s on openSUSE MicroOS. Installed with Ansible and reconciled by Flux from clusters/k3s.
tags: [kubernetes, k3s, microos, ansible]
status: draft
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: ansible-inventory
    resource: https://github.com/gorlins/home_ops/blob/main/inventory.yml
  - id: k3s-playbooks
    resource: https://github.com/gorlins/home_ops/tree/main/playbooks/k3s
  - id: k3s-flux
    resource: https://github.com/gorlins/home_ops/tree/main/clusters/k3s
  - id: shared-infra
    resource: https://github.com/gorlins/home_ops/tree/main/clusters/infra
---

# Current state

- Nodes `uk3s-1..3` + `mini`, all servers. API VIP `10.10.10.88` via kube-vip. See [Nodes](../hardware/nodes.md).
- Installed and upgraded with Ansible ([`playbooks/k3s/`](https://github.com/gorlins/home_ops/tree/main/playbooks/k3s), [`roles/`](https://github.com/gorlins/home_ops/tree/main/roles)).
  The `partition` and `k3s_storage` roles carve out local-path and Longhorn partitions.
- Flux syncs `./clusters/k3s`, which pulls in the shared `./clusters/infra`:
  Cilium with its own Gateway API implementation (Gateway `cilium` on 10.10.10.160), cert-manager,
  Dex, kured, Longhorn and kube-prometheus-stack.

This is the first cluster on the multi-cluster `clusters/` layout that the repo is meant
to converge on. See [Flux and repo layout](../gitops/flux.md).

# Decisions

## Build a second cluster on k3s + MicroOS

- **Confidence:** unknown. Not yet recorded by the owner.

**Why:** _To fill in: what is this cluster for (testing, a different failure domain, Mac mini hardware, learning k3s)?_

**Trade-offs:** Two OS and install toolchains to maintain: Ansible + k3s, and talhelper + Talos.

## Use Cilium Gateway API on k3s, Envoy Gateway on Talos

- **Confidence:** inferred

**Why:** Not recorded. The two clusters currently use different ingress stacks.
Decide whether they should converge. See [open questions](../open-questions.md).
