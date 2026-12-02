---
type: Platform Component
title: Renovate
description: Automated updates for images, charts, Talos, Terraform providers and VM images, and the auto-merge policy.
tags: [maintenance, renovate]
generated: { by: "process:claude-code", at: "2026-12-02T14:00:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:27:46Z" }
sources:
  - id: renovate-config
    resource: ../../.renovaterc.jsonc
---

# Current state

Renovate ([`.renovaterc.jsonc`](../../.renovaterc.jsonc)) runs with semantic commits and a dependency
dashboard. Minor, patch and digest updates **auto-merge straight to `main`** (branch automerge),
some only after a 3-day minimum release age. New feature releases (`x.y.0`)
and all major updates wait **60 days**. After that, minor ones auto-merge as usual; majors always get a PR. Some packages are capped: Ceph CSI below v3.18 and the Ceph image at v20.2.x
(see [Storage classes](../storage/storage-classes.md)), including the `ceph/ceph` tag the Grafana Ceph dashboards use.
Renovate ignores SOPS files, `.mise.toml` (its tools are commented out) and everything under `archived/` and `templates/`.
Every HelmRelease sets `chart.spec.version` so Renovate can track it. A release without a version silently follows the latest chart. Major updates get PRs.
Renovate's Flux manager matches a HelmRelease to its HelmRepository by name and `metadata.namespace` as written in the file
(kustomize's `namespace:` isn't applied), so HelmRepositories and HelmReleases that share a name with another app's set
`metadata.namespace` explicitly. Otherwise a release matches several repositories and Renovate warns
`Excess registryUrls found for datasource lookup`.
Ansible Galaxy collections pinned by git URL in [`requirements.yaml`](../../requirements.yaml) (k3s-ansible) are looked up with `git-tags`:
the ansible-galaxy manager gives github.com URLs the `github-tags` datasource with the full URL as the package name, which fails with `no-result`. Most commits in the git history are Renovate's.

# Decisions

## Auto-merge minor and patch updates

- **Confidence:** confirmed

**Why:** With dozens of components, updating by hand doesn't happen.

**Trade-offs:** A bad patch can roll out while nobody is watching. The mitigations are the
release-age delay, `flux-local` CI, Flux's rollback, and Gatus alerts.

## Hold new releases for 60 days; never auto-merge majors

- **Decided:** 2026-12-01 · **Confidence:** confirmed

**Why:** First releases of a new minor or major often have problems, so they wait 60 days. A feature bump
(e.g. `1.9.1 → 1.10.0`) can then auto-merge like any minor update. A breaking bump (e.g. `1.9 → 2.0`) also waits
60 days but always gets a PR, because it may need config changes. Skipping `.0` releases outright meant some updates
never arrived. A chart with no `.1` yet stayed out of reach (e.g. `ceph-csi-drivers` 1.1.0), and so did
versions like `1.0.4`, because the old pattern also matched `.0.`.

**Previously:** `.0` releases were never offered (`allowedVersions: "!/\.0($|\.)/"`). Major updates got a PR straight away.

**Trade-offs:** Packages whose registry gives no release timestamp can't pass a minimum release age,
so their new releases still won't be offered.
