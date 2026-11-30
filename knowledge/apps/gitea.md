---
type: Application
title: Gitea
description: Self-hosted git with an Actions runner that uses a privileged Docker-in-Docker sidecar.
tags: [ci, gitea, security]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: gitea
    resource: https://github.com/gorlins/home_ops/tree/main/kubernetes/apps/gitea
  - id: runner-readme
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/gitea-runner/README.md
---

# Current state

- Gitea runs with a CloudNativePG database and Authentik login, on `envoy-internal` only.
- The runner uses the official `gitea/helm-actions` chart: a `gitea/runner` container plus a privileged
  `docker:dind` native sidecar, in a namespace labelled `pod-security.kubernetes.io/enforce: privileged`.
  Its `/data` is on Longhorn. It registers with an instance-level token.
- Setup is in the [runner README](https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/gitea-runner/README.md).

# Decisions

## Run the Actions runner with privileged dind

- **Decided:** 2026-11 · **Confidence:** inferred (from the runner README)

**Why:** It's the mode the official Helm chart supports today.

**Alternatives:** The runner's `kubernetes://` mode (no privileged pod) isn't supported by the chart yet.
Rootless dind, Kaniko and BuildKit haven't been tried.

**Trade-offs:** **Any workflow on this runner effectively has root on its node.** Only trusted repos may use it.
