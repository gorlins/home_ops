---
id: ADR-0015
title: Self-hosted Gitea with an act runner using a privileged dind sidecar
status: accepted
date: 2026-11-29
tags: [ci, gitea, security]
confidence: confirmed
---

# ADR-0015: Gitea with a dind-based Actions runner

## Context

I want self-hosted git with GitHub-Actions-compatible CI.

## Decision

Run **Gitea** (CNPG Postgres, Authentik login, `envoy-internal` only) and the
official `gitea/helm-actions` runner: a `gitea/runner` container plus a
privileged `docker:dind` native sidecar, in a namespace labelled
`pod-security.kubernetes.io/enforce: privileged`. Registration uses an
instance-level token.

## Alternatives considered

- **Kubernetes-mode runner (`kubernetes://` label)**: no privileged pod, but the
  Helm chart doesn't support it yet.
- **Rootless dind / Kaniko / BuildKit**: not tried yet.

## Consequences

- **Any workflow on this runner effectively has root on its node.** Only trusted
  repos may use it.
- See `../../kubernetes/apps/gitea-runner/README.md` for setup.
