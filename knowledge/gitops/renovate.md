---
type: Platform Component
title: Renovate
description: Automated updates for images, charts, Talos, Terraform providers and VM images, and the auto-merge policy.
tags: [maintenance, renovate]
generated: { by: "process:claude-code", at: "2026-12-01T21:00:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:27:46Z" }
sources:
  - id: renovate-config
    resource: ../../.renovaterc.jsonc
---

# Current state

Renovate ([`.renovaterc.jsonc`](../../.renovaterc.jsonc)) runs with semantic commits and a dependency
dashboard. Minor, patch and digest updates **auto-merge straight to `main`** (branch automerge),
some only after a 3-day minimum release age. `.0` releases (any version containing `.0.` or ending in `.0`)
wait **60 days** before Renovate offers them, and are never auto-merged: they always get a PR. Some packages are capped: Ceph CSI below v3.18 and the Ceph image at v20.2.x
(see [Storage classes](../storage/storage-classes.md)), including the `ceph/ceph` tag the Grafana Ceph dashboards use.
Renovate ignores SOPS files, `.mise.toml` (its tools are commented out) and everything under `archived/` and `templates/`.
Every HelmRelease sets `chart.spec.version` so Renovate can track it. A release without a version silently follows the latest chart. Major updates get PRs. Most commits in the git history are Renovate's.

# Decisions

## Auto-merge minor and patch updates

- **Confidence:** confirmed

**Why:** With dozens of components, updating by hand doesn't happen.

**Trade-offs:** A bad patch can roll out while nobody is watching. The mitigations are the
release-age delay, `flux-local` CI, Flux's rollback, and Gatus alerts.

## Hold .0 releases for 60 days instead of skipping them

- **Decided:** 2026-12-01 · **Confidence:** confirmed

**Why:** First releases of a new minor or major often have problems, so they wait. But skipping them outright meant
some updates never arrived. A chart with no `.1` yet stayed out of reach (e.g. `ceph-csi-drivers` 1.1.0), and so did
versions like `1.0.4`, because the pattern also matches `.0.`.

Once offered, they still get a PR rather than auto-merging, so a person looks at each first release.

**Previously:** `.0` releases were never offered (`allowedVersions: "!/\.0($|\.)/"`).

**Trade-offs:** Packages whose registry gives no release timestamp can't pass a minimum release age,
so their `.0` releases still won't be offered.
