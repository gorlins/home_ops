---
id: ADR-0016
title: Keep some services outside Kubernetes as Docker Compose stacks
status: accepted
date: 2026-11-29
tags: [docker, services]
confidence: inferred
---

# ADR-0016: Keep some services outside Kubernetes as Docker Compose stacks

## Context

Some services either manage the cluster (Omni), are built around Docker
(Nextcloud AIO needs the Docker socket), or are simpler as an appliance.

## Decision

Run them as Compose stacks in `stacks/` (Omni + Dex, Nextcloud AIO, Paperless,
cloudflared), deployed through Portainer stacks or `docker compose`. Portainer
itself was moved out of the cluster (`archived/portainer`).

## Consequences

- Good: no circular dependencies; Nextcloud AIO's own backup works as designed.
- Cost: these hosts aren't GitOps-reconciled or Renovate-pinned (Nextcloud uses `:latest`).
- Follow-up: record which host runs each stack, and how its data is backed up.
