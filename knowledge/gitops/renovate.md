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
  - id: renovate-ansible-galaxy-git-dep
    resource: https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/modules/manager/ansible-galaxy/collections.ts#L53-L75
    title: Renovate ansible-galaxy manager, handleGitDep (github.com URLs get github-tags with the full URL as packageName)
  - id: renovate-template-replace
    resource: https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/util/template/index.ts#L49-L50
    title: Renovate template helper `replace` (regex find, global)
  - id: renovate-minimum-release-age-behaviour
    resource: https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/config/options/index.ts#L2499-L2507
    title: Renovate option minimumReleaseAgeBehaviour (default timestamp-required)
  - id: renovate-github-graphql-fetcher
    resource: https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/util/github/graphql/datasource-fetcher.ts#L102-L103
    title: Renovate GitHub GraphQL fetcher (splits packageName on '/' into owner and repo)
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
Ansible Galaxy collections pinned by git URL in [`requirements.yaml`](../../requirements.yaml) (k3s-ansible) have their package name rewritten
from the full URL to `owner/repo` so `github-tags` can find them (see the decision below). Most commits in the git history are Renovate's.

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

## Rewrite Ansible Galaxy git collections to `owner/repo` for `github-tags`

- **Decided:** 2026-12-02 · **Confidence:** inferred

**Why:** Renovate logged `Failed to look up github-tags package https://github.com/k3s-io/k3s-ansible.git: no-result`
for `requirements.yaml`, although tag `1.2.2` exists. No upstream issue or docs describe it; the cause is in Renovate's source
(checked at commit `a869e4f`, 2026-12-02). For a `type: git` collection on github.com, the ansible-galaxy manager's
[`handleGitDep`](https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/modules/manager/ansible-galaxy/collections.ts#L53-L75)
picks the `github-tags` datasource but sets `packageName` to the whole URL. `github-tags` queries GitHub's GraphQL API, and its
[fetcher](https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/util/github/graphql/datasource-fetcher.ts#L102-L103)
splits `packageName` on `/` into owner and repo, so it asks for owner `https:` and an empty repo name, and finds nothing.
The upstream tests expect the full URL as `packageName`, so a Renovate upgrade won't fix it.
A package rule in [`.renovaterc.jsonc`](../../.renovaterc.jsonc) uses `overridePackageName` with Renovate's
[`replace` template helper](https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/util/template/index.ts#L49-L50) to turn
`https://github.com/<owner>/<repo>[.git]` into `<owner>/<repo>` for `ansible-galaxy` deps on `github-tags`.
The template was checked against Renovate 41's template engine.

**Rejected:** switching these deps to the `git-tags` datasource, which accepts the full URL. It returns no release dates, and
[`minimumReleaseAgeBehaviour`](https://github.com/renovatebot/renovate/blob/a869e4f8b64c700bd2846004df682422d4608592/lib/config/options/index.ts#L2499-L2507) defaults to `timestamp-required`,
so the 3-day `minimumReleaseAge` on minor and patch updates would have blocked k3s-ansible updates for good.

**Trade-offs:** Collections listed as `git@github.com:` SSH URLs aren't matched by the rule.
