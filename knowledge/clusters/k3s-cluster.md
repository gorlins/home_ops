---
type: Cluster
title: k3s cluster
description: A second cluster, still being built, running k3s on openSUSE MicroOS. Installed with Ansible and reconciled by Flux from clusters/k3s.
tags: [kubernetes, k3s, microos, ansible]
status: draft
generated: { by: "process:claude-code", at: "2026-12-13T17:22:25Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T03:34:08Z", x-home-ops-via: pr }
sources:
  - id: ansible-inventory
    resource: ../../ansible/inventory/00-static.yml
  - id: k3s-playbooks
    resource: ../../ansible/playbooks/k3s
  - id: k3s-flux
    resource: ../../clusters/k3s
  - id: shared-infra
    resource: ../../clusters/infra
---

# Current state

- Nodes `uk3s-1..3` + `mini`, all servers. API VIP `10.10.10.88` via kube-vip. See [Nodes](../hardware/nodes.md).
- Installed and upgraded with Ansible ([`ansible/playbooks/k3s/`](../../ansible/playbooks/k3s), [`ansible/roles/`](../../ansible/roles)).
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

A draft record proposes retiring this cluster in favour of Talos management, prod and dev clusters:
[Proposed: Talos clusters managed by Omni from a small management cluster](../decisions/2026-12-13-kubernetes-platform-and-hardware.md).

## Use Cilium Gateway API on k3s, Envoy Gateway on Talos

- **Confidence:** inferred

**Why:** Not recorded. The two clusters currently use different ingress stacks.
Decide whether they should converge. See [open questions](../open-questions.md).
