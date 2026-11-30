---
type: Platform Component
title: Renovate
description: Automated updates for images, charts, Talos, Terraform providers and VM images, and the auto-merge policy.
tags: [maintenance, renovate]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: renovate-config
    resource: https://github.com/gorlins/home_ops/blob/main/.renovaterc.json5
---

# Current state

Renovate ([`.renovaterc.json5`](https://github.com/gorlins/home_ops/blob/main/.renovaterc.json5)) runs with semantic commits and a dependency
dashboard. Minor, patch and digest updates **auto-merge straight to `main`** (branch automerge),
some only after a 3-day minimum release age. Major updates get PRs. Most commits in the git history are Renovate's.

# Decisions

## Auto-merge minor and patch updates

- **Confidence:** inferred

**Why:** With dozens of components, updating by hand doesn't happen.

**Trade-offs:** A bad patch can roll out while nobody is watching. The mitigations are the
release-age delay, `flux-local` CI, Flux's rollback, and Gatus alerts.
