---
type: Application
title: Compose stacks
description: Services that run as Docker Compose stacks outside Kubernetes (Omni + Dex, Nextcloud AIO, Paperless, cloudflared), and why.
tags: [docker, services]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: stacks
    resource: https://github.com/gorlins/home_ops/tree/main/stacks
---

# Current state

The stacks live in [`stacks/`](https://github.com/gorlins/home_ops/tree/main/stacks) and are deployed with Portainer stacks or `docker compose`:

| Stack | Why it's outside Kubernetes |
|-------|-----------------------------|
| Omni + Dex | It manages Talos clusters, so it shouldn't run inside one |
| Nextcloud AIO | It's built around the Docker socket, and its own backup expects that setup |
| Paperless | Probably simpler as an appliance (inferred) |
| cloudflared | A tunnel that doesn't depend on the cluster (inferred) |

Portainer itself was moved out of the cluster (`archived/portainer`).

# Decisions

## Keep some services out of Kubernetes

- **Confidence:** inferred

**Why:** It avoids circular dependencies, and fits apps that are designed around Docker.

**Trade-offs:** These stacks aren't reconciled by GitOps or pinned by Renovate (Nextcloud uses `:latest`).
Which host runs each stack, and how its data is backed up, isn't recorded yet.
