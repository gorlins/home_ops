---
type: Platform Component
title: Flux and repo layout
description: How Flux turns this repo into cluster state, the two directory layouts (kubernetes/ and clusters/), and the plan to converge on clusters/.
tags: [gitops, flux, layout]
generated: { by: "process:claude-code", at: "2026-12-12T05:22:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-11-30T03:27:24Z" }
sources:
  - id: flux-cluster
    resource: ../../kubernetes/flux/cluster/ks.yaml
  - id: k3s-sync
    resource: ../../clusters/k3s/flux-system/gotk-sync.yaml
  - id: bootstrap
    resource: ../../bootstrap/helmfile.d
  - id: flux-local
    resource: ../../.github/workflows/flux-local.yaml
---

# Current state

The repo has **two layouts**, one per cluster:

| Layout | Cluster | Flux install | Structure |
|--------|---------|--------------|-----------|
| `kubernetes/` | [Talos](../clusters/talos-cluster.md) | flux-operator + `FluxInstance`, bootstrapped by helmfile (`bootstrap/`: Cilium, Spegel, cert-manager, Flux) | `kubernetes/apps/<namespace>/<app>/`: `ks.yaml` plus the HelmRelease and its source. Shared Kustomize components in `kubernetes/components/` (`common` for cluster secrets, `cnpg-backup`, `gatus`) |
| `clusters/` | [k3s](../clusters/k3s-cluster.md) | `flux bootstrap` (`gotk-components.yaml`) | `clusters/<cluster>/` per cluster, plus `clusters/infra/` shared between clusters, plus `clusters/components/` |

`kubernetes/` came from [onedr0p/cluster-template](https://github.com/onedr0p/cluster-template)
and is the original structure, built for a single cluster.

## Talos cluster: one Flux Kustomization per app

Flux applies one root Kustomization, `cluster-apps` ([`kubernetes/flux/cluster/ks.yaml`](../../kubernetes/flux/cluster/ks.yaml)).
It builds `kubernetes/apps/`, where each namespace folder holds a `namespace.yaml`, the `common` component and one
`ks.yaml` per app. Each `ks.yaml` is a Flux Kustomization whose `path` is its own folder; that folder's
`kustomization.yaml` lists the app's manifests and leaves `ks.yaml` out, so a Kustomization never applies itself.

Settings every app shares are patched onto every app Kustomization by `cluster-apps`, not repeated in each `ks.yaml`:
SOPS decryption, `${...}` substitution from `cluster-secrets`, a 2-minute retry, and the HelmRelease remediation
defaults (retry a failed install indefinitely, roll back a failed upgrade after 3 retries). A `ks.yaml` or HelmRelease
only holds what is specific to that app: its path, `dependsOn`, health checks, substitutions and deliberate overrides.
Everything else is left at Flux's defaults. The SOPS key is global (kustomize-controller's `--sops-age-secret`), so it
exists only in `flux-system`. Apps that are turned off move to `archived/`
rather than being deleted. On PRs, the `flux-local` workflow tests and diffs the `kubernetes/` tree.

# Decisions

- [One Flux Kustomization per app, shared settings set once](../decisions/2026-12-12-flux-kustomization-per-app.md) (2026-12-12)

## Converge on `clusters/` for multiple clusters

- **Decided:** 2026 (owner, PR review) · **Confidence:** confirmed

**Why:** `kubernetes/` assumes one cluster. With a second cluster, shared infrastructure
(cert-manager, Cilium, monitoring, ...) should be defined once and pulled in by each
cluster, with per-cluster overlays for the differences.

**Trade-offs / open work:** The Talos cluster's apps still live under `kubernetes/`. Moving
them means re-pointing that cluster's Flux sync path without pruning running workloads.
`flux-local` CI and the Renovate paths would also need updating. Tracked in [open questions](../open-questions.md).

## Use Flux for GitOps

- **Confidence:** confirmed

**Why:** I want to deploy with Helm as much as possible, and Flux's `HelmRelease` keeps Helm as the
deployment mechanism. The template ecosystem (flux-local, Renovate presets, community repos to borrow from)
is also built on Flux, and a webhook lets Flux reconcile within seconds of a push.

**Alternatives:** Argo CD renders charts itself instead of using Helm releases, so it doesn't fit the Helm-first approach.
