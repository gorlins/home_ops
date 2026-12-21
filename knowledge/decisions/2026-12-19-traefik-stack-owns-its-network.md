---
type: Decision
title: The Traefik stack owns its network, and Traefik leaves host networking
description: "stacks/traefik declares the `traefik` network that routed stacks join, instead of Ansible creating `public`; so Traefik publishes 80/443 from that network and reaches host services at host.docker.internal rather than localhost."
tags: [decision, networking, docker]
status: stable
x-home-ops-decided: 2026-12-19
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-19T01:25:47Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-19T01:28:27Z", x-home-ops-via: pr }
sources:
  - id: stack
    resource: ../../stacks/traefik
  - id: compose-loader
    resource: https://github.com/docker/compose/blob/main/internal/projectloader/loader.go
    title: Compose drops networks that no service joins
---

# Context and problem

[Traefik on each Docker host](2026-12-18-traefik-on-each-docker-host.md) ran Traefik on the host's network and had
Ansible create the `public` network that routed stacks join. The owner wanted the network to belong to the Traefik
stack instead, since nothing else uses it. Compose only creates networks that one of its services joins, and a
host-network container joins none, so the stack can own the network only if Traefik leaves host networking.

This record changes only Traefik's networking; the rest of that record stands.

# Considered options

1. **The stack owns a `traefik` network**; Traefik joins it and publishes 80 and 443.
2. **Rename the network to `traefik`**, still created by Ansible; Traefik keeps host networking.
3. **No change.**

# Outcome

**Option 1** (the owner, 2026-12-19). The network is defined with the only thing that needs it, and Ansible no
longer touches Docker networks.

# Consequences

- Good: one place defines the network; stacks join it as `external: true`.
- Bad: a routed stack can't start on a host until its Traefik stack has run once.
- Bad: routes to services outside Docker go through the Docker gateway (`host.docker.internal`), not `localhost`. On
  omv, OMV's podman plugins sit behind Docker's FORWARD policy, which may block them until a `DOCKER-USER` rule
  allows it.

# Confirmation

`docker network inspect traefik` shows Traefik and the routed stacks, and `omv.<domain>` and `filebrowser.<domain>`
load through it.
