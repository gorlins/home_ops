---
type: Decision
title: "Superseded: Komodo follows git by polling, with its resources declared in a Resource Sync"
description: "Superseded by a GitHub webhook with an hourly fallback (2026-12-21-komodo-gitops-by-webhook.md). Komodo's Stacks and a scheduled Procedure are declared in stacks/komodo.toml; every 5 minutes the Procedure applies that file and redeploys Stacks whose files changed. No GitHub webhooks, since Komodo isn't reachable from the internet."
tags: [decision, docker, komodo, gitops]
status: deprecated
superseded_by: 2026-12-21-komodo-gitops-by-webhook.md
x-home-ops-decided: 2026-12-19
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-19T14:01:37Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-19T14:09:11Z", x-home-ops-via: pr }
sources:
  - id: resources
    resource: ../../stacks/komodo.toml
  - id: webhooks
    resource: https://github.com/moghtech/komodo/blob/main/docsite/docs/automate/webhooks.md
    title: Komodo webhooks
---

# Context and problem

Stacks were created by hand in Komodo's UI and redeployed by hand after a push. Komodo can redeploy on a GitHub
webhook, but Komodo is LAN-only, so GitHub can't reach it.

# Considered options

1. **Poll:** a scheduled Procedure runs the Resource Sync and `BatchDeployStackIfChanged`.
2. **Webhooks through a public proxy** for `/listener` only (e.g. the cloudflared tunnel).
3. **Stay manual.**

# Outcome

**Option 1** (the owner, 2026-12-19). A few minutes' delay costs nothing in a homelab, and nothing of Komodo faces
the internet. Option 2 stays open if the delay ever matters.

# Consequences

- Good: a merge to `main` reaches every declared Stack without a click.
- Bad: up to 5 minutes' delay.
- Bad: Stacks whose environment holds secrets stay UI-defined until those secrets have a home outside the file; the
  Procedure still redeploys them when their files change.

# Confirmation

The `gitops` Procedure runs every 5 minutes and the `home-ops` sync has no pending changes after a merge.
