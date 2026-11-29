---
id: ADR-0004
title: GitOps with Flux, based on onedr0p/cluster-template
status: accepted
date: 2026-11-29
tags: [gitops, flux]
confidence: inferred
---

# ADR-0004: GitOps with Flux, based on onedr0p/cluster-template

## Context

The cluster should be fully reproducible from git, and updates should be reviewed.

## Decision

Use **Flux** (installed via flux-operator + `FluxInstance`) watching this repo.
The layout follows [onedr0p/cluster-template](https://github.com/onedr0p/cluster-template):
`kubernetes/apps/<namespace>/<app>/ks.yaml` → `app/` with a HelmRelease.
Shared pieces are Kustomize components in `kubernetes/components/`
(`common` for SOPS + cluster secrets, `cnpg-backup`, `gatus`). Bootstrap
(Cilium, Spegel, cert-manager, Flux) is done once with helmfile (`bootstrap/`).

## Alternatives considered

- **Argo CD**: good UI, but the template ecosystem (flux-local, Renovate
  config, community examples) is Flux-based. _(inferred)_
- **Roll my own layout**: the template gives a known-good structure and makes
  community repos easy to borrow from.

## Consequences

- Good: PRs show HelmRelease diffs (`flux-local` workflow); Flux webhook gives
  near-instant reconcile on push.
- Cost: the top-level `README.md` is still the template README, not a description
  of this lab. `docs/` now fills that gap.
- Disabled apps are moved to `archived/` rather than deleted, so they can be revived.
