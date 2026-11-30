---
type: Application
title: Gitea
description: Self-hosted git for private repos with sensitive content, plus an Actions runner that uses a privileged Docker-in-Docker sidecar.
tags: [ci, gitea, security]
generated: { by: "process:claude-code", at: "2026-11-30T03:42:24Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:42:24Z" }
sources:
  - id: gitea
    resource: ../../kubernetes/apps/gitea
  - id: runner-readme
    resource: ../../kubernetes/apps/gitea-runner/README.md
---

# Current state

- **Scope:** Gitea is only for personal repos with sensitive content that shouldn't be hosted externally.
  The runner only runs tests for those repos. All other code lives on an external host.
- Gitea runs with a CloudNativePG database and Authentik login, on `envoy-internal` only.
- The runner uses the official `gitea/helm-actions` chart: a `gitea/runner` container plus a privileged
  `docker:dind` native sidecar, in a namespace labelled `pod-security.kubernetes.io/enforce: privileged`.
  Its `/data` is on Longhorn. It registers with an instance-level token.
- Setup is in the [runner README](../../kubernetes/apps/gitea-runner/README.md).

# Decisions

## Run the Actions runner with privileged dind

- **Decided:** 2026-11 · **Confidence:** confirmed

**Why:** It's the mode the official Helm chart supports today.

**Alternatives:** The runner's `kubernetes://` mode (no privileged pod) isn't supported by the chart yet.
Rootless dind, Kaniko and BuildKit haven't been tried.

**Trade-offs:** **Any workflow on this runner effectively has root on its node.** Only trusted repos may use it.
That's acceptable here because it only runs my own private repos.

## Keep Gitea for sensitive repos

- **Confidence:** confirmed · **Status:** under review

**Why:** Gitea is light and has worked well locally.

**Trade-offs:** Its MCP server and Claude integration are weaker than GitHub's. For example, Claude can't
reply directly to PR comments. Self-hosted GitLab would give a better MCP experience, but is probably
overkill. Tracked in [open questions](../open-questions.md).
