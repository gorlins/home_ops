---
type: Application
title: Compose stacks
description: Services that run as Docker Compose stacks outside Kubernetes (Omni + Dex, Nextcloud AIO, Paperless, cloudflared), deployed with Komodo, and why.
tags: [docker, services]
generated: { by: "process:claude-code", at: "2026-11-30T01:45:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:22:35Z" }
sources:
  - id: stacks
    resource: ../../stacks
---

# Current state

The stacks live in [`stacks/`](../../stacks) and are deployed with **Komodo**.

| Stack | Why it's outside Kubernetes | Future |
|-------|-----------------------------|--------|
| Omni + Dex | It manages Talos clusters, so it shouldn't run inside one | Depends on the Talos management decision ([Talos cluster](../clusters/talos-cluster.md)) |
| Nextcloud AIO | AIO has features the Helm release doesn't, including its built-in backup | Would consider moving to Kubernetes later |
| Paperless | There's no official Helm chart | Considering moving to Kubernetes |
| cloudflared | The tunnel for the Docker apps. The Kubernetes cluster has its own tunnel | Would consider merging the two tunnels, but keeping Docker apps independent of Kubernetes is worth something |

# Decisions

## Deploy Docker stacks with Komodo

- **Confidence:** confirmed

**Why:** Not recorded yet.

**Previously:** Portainer stacks. Portainer once ran in the cluster too (`archived/portainer`).

## Keep some services out of Kubernetes

- **Confidence:** confirmed (per-stack reasons above)

**Why:** It avoids circular dependencies, and fits apps that are designed around Docker.

**Trade-offs:** These stacks aren't reconciled by Flux or pinned by Renovate (Nextcloud uses `:latest`).
Which host runs each stack, and how its data is backed up, isn't recorded yet.
