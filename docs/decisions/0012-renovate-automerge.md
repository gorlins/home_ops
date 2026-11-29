---
id: ADR-0012
title: Renovate with branch auto-merge for minor/patch updates
status: accepted
date: 2026-11-29
tags: [maintenance, renovate]
confidence: inferred
---

# ADR-0012: Renovate with branch auto-merge for minor/patch updates

## Context

Dozens of charts and images, plus Talos, Kubernetes, Terraform providers and
VM image checksums, go stale fast. Manual updates don't happen.

## Decision

Renovate (`.renovaterc.json5`) with semantic commits and a dependency dashboard.
Minor/patch/digest updates **auto-merge directly to `main`** (branch automerge),
some after a 3-day minimum release age. Majors get PRs.

## Consequences

- Good: the cluster stays current with almost no effort (most commits in
  `git log` are Renovate's).
- Risk: an auto-merged patch can break things while I'm away. Mitigations are
  the release-age delay, `flux-local` CI, and Flux rollbacks. Gatus alerts are
  the backstop.
