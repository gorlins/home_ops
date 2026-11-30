---
type: Platform Component
title: Flux and repo layout
description: How Flux turns this repo into cluster state, the two directory layouts (kubernetes/ and clusters/), and the plan to converge on clusters/.
tags: [gitops, flux, layout]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: flux-cluster
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/flux/cluster/ks.yaml
  - id: k3s-sync
    resource: https://github.com/gorlins/home_ops/blob/main/clusters/k3s/flux-system/gotk-sync.yaml
  - id: bootstrap
    resource: https://github.com/gorlins/home_ops/tree/main/bootstrap/helmfile.d
  - id: flux-local
    resource: https://github.com/gorlins/home_ops/blob/main/.github/workflows/flux-local.yaml
---

# Current state

The repo has **two layouts**, one per cluster:

| Layout | Cluster | Flux install | Structure |
|--------|---------|--------------|-----------|
| `kubernetes/` | [Talos](../clusters/talos-cluster.md) | flux-operator + `FluxInstance`, bootstrapped by helmfile (`bootstrap/`: Cilium, Spegel, cert-manager, Flux) | `kubernetes/apps/<namespace>/<app>/ks.yaml` → `app/` HelmRelease. Shared Kustomize components in `kubernetes/components/` (`common` for SOPS and cluster secrets, `cnpg-backup`, `gatus`) |
| `clusters/` | [k3s](../clusters/k3s-cluster.md) | `flux bootstrap` (`gotk-components.yaml`) | `clusters/<cluster>/` per cluster, plus `clusters/infra/` shared between clusters, plus `clusters/components/` |

`kubernetes/` came from [onedr0p/cluster-template](https://github.com/onedr0p/cluster-template)
and is the original structure, built for a single cluster. Apps that are turned off move to `archived/`
rather than being deleted. On PRs, the `flux-local` workflow tests and diffs the `kubernetes/` tree.

# Decisions

## Converge on `clusters/` for multiple clusters

- **Decided:** 2026 (owner, PR review) · **Confidence:** confirmed

**Why:** `kubernetes/` assumes one cluster. With a second cluster, shared infrastructure
(cert-manager, Cilium, monitoring, ...) should be defined once and pulled in by each
cluster, with per-cluster overlays for the differences.

**Trade-offs / open work:** The Talos cluster's apps still live under `kubernetes/`. Moving
them means re-pointing that cluster's Flux sync path without pruning running workloads.
`flux-local` CI and the Renovate paths would also need updating. Tracked in [open questions](../open-questions.md).

## Use Flux for GitOps

- **Confidence:** inferred

**Why:** The template ecosystem (flux-local, Renovate presets, community repos to borrow from) is built on Flux.
A webhook lets Flux reconcile within seconds of a push.

**Alternatives:** Argo CD has a better UI, but there are fewer examples in this ecosystem (inferred).
