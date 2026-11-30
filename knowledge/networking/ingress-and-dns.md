---
type: Platform Component
title: Ingress and DNS
description: How traffic reaches apps. Envoy Gateway with internal and external Gateways, a Cloudflare tunnel, split DNS via k8s-gateway, and cert-manager.
tags: [network, ingress, dns, gateway-api]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: envoy
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/network/envoy-gateway/app/envoy.yaml
  - id: network-apps
    resource: https://github.com/gorlins/home_ops/tree/main/kubernetes/apps/network
  - id: traefik
    resource: https://github.com/gorlins/home_ops/tree/main/kubernetes/apps/traefik
---

# Current state (Talos cluster)

| Piece | Role |
|-------|------|
| Envoy Gateway | Two Gateways: `envoy-external` (public) and `envoy-internal` (LAN). Apps attach an `HTTPRoute` to one of them |
| cloudflared (`cloudflare-tunnel`) | Outbound tunnel from Cloudflare to `envoy-external`. No inbound ports are open |
| external-dns (`cloudflare-dns`) | Creates public Cloudflare records for external routes |
| k8s-gateway | Answers LAN DNS for `${SECRET_DOMAIN}`. Home DNS conditionally forwards that domain to it (split-horizon) |
| cert-manager | Wildcard certificate via Cloudflare DNS-01 |
| Traefik | Legacy. Still serves the Longhorn UI Ingress and the Authentik forward-auth middleware |

Public today: Immich, Authentik, the Flux webhook. Everything else (Grafana, Gitea, Gatus, ...) is internal only.

The k3s cluster uses **Cilium's** Gateway API instead (see [k3s cluster](../clusters/k3s-cluster.md)).

# Decisions

## Use Gateway API through Envoy Gateway

- **Confidence:** inferred

**Why:** Gateway API is the direction Kubernetes ingress is heading, and the upstream template moved to Envoy Gateway.
Making an app public or private is a one-line `parentRefs` change.

**Previously:** Traefik with Ingress objects. It hasn't been fully retired (see [open questions](../open-questions.md)).

**Trade-offs:** Two ingress controllers run until Traefik is gone.

## Expose public apps through a Cloudflare tunnel

- **Confidence:** inferred

**Why:** No port forwarding, and the home IP isn't exposed.

**Alternatives:** Port forwarding to a public IP. A VPN (Tailscale/WireGuard) for remote access. Neither is used. Why not isn't recorded.

**Trade-offs:** Public access depends on Cloudflare.
