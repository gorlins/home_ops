---
type: Platform Component
title: Ingress and DNS
description: How traffic reaches apps. Envoy Gateway with internal and external Gateways, a Cloudflare tunnel, LAN DNS records on the UniFi gateway, and cert-manager.
tags: [network, ingress, dns, gateway-api]
generated: { by: "process:claude-code", at: "2026-12-13T05:10:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-11-30T03:31:32Z" }
sources:
  - id: envoy
    resource: ../../kubernetes/apps/network/envoy-gateway/envoy.yaml
  - id: network-apps
    resource: ../../kubernetes/apps/network
  - id: traefik
    resource: ../../kubernetes/apps/traefik
---

# Current state (Talos cluster)

| Piece | Role |
|-------|------|
| Envoy Gateway | Two Gateways: `envoy-external` (public) and `envoy-internal` (LAN). Apps attach an `HTTPRoute` to one of them |
| cloudflared (`cloudflare-tunnel`) | Outbound tunnel from Cloudflare to `envoy-external`. No inbound ports are open |
| external-dns (`cloudflare-dns`) | Creates public Cloudflare records for external routes |
| LAN DNS | Records on the UniFi gateway, not forwarded to the cluster: app names resolve through a CNAME to `k8s_gateway.${SECRET_DOMAIN}`, which points at `envoy-internal` (10.10.10.3) (owner's `dig`, 2026-12-13). Non-HTTP services such as the SMB gateway get their own A record there |
| k8s-gateway | Runs at 10.10.10.2 and would answer for `${SECRET_DOMAIN}` from HTTPRoutes and annotated Services, but nothing forwards to it, so LAN clients don't use it. An earlier version of this page said home DNS forwarded the domain to it |
| cert-manager | Wildcard certificate via Cloudflare DNS-01 |
| Traefik | Still runs only for forward auth (Authentik middleware) and the Longhorn UI Ingress |

Public today: Immich, Authentik, the Flux webhook. Everything else (Grafana, Gitea, Gatus, ...) is internal only.

The k3s cluster uses **Cilium's** Gateway API instead (see [k3s cluster](../clusters/k3s-cluster.md)).

# Decisions

## Use Gateway API (implementation not settled)

- **Confidence:** confirmed (Gateway API) · **Status:** implementation under review

**Why:** Gateway API is where Kubernetes ingress is heading, and making an app public or private is a
one-line `parentRefs` change. **I have no preference for which implementation**. I want the simplest
one that does the job. I don't remember why I moved the Talos cluster to Envoy Gateway instead of
Cilium's built-in Gateway (probably because the upstream template did).

**Previously:** Traefik with Ingress objects. It's still running for forward auth.

**The blocker is forward auth.** Traefik's ForwardAuth middleware is the only way I know to put apps behind
Authentik, which is why Traefik hasn't been retired. How each implementation handles it (to verify before migrating):

| Implementation | Forward auth / SSO | Notes |
|----------------|--------------------|-------|
| Envoy Gateway | `SecurityPolicy` with `extAuth` (Authentik's proxy outpost has an Envoy endpoint) or native `oidc` | Already runs on Talos; would let Traefik go |
| Traefik (Gateway API provider) | ForwardAuth middleware attached to an `HTTPRoute` through an `ExtensionRef` filter | Ships with k3s (weak preference); one tool for Ingress and Gateway API; needs Cilium for LoadBalancer IPs |
| Cilium Gateway | No external-auth filter | Simplest, but auth would need a separate proxy (e.g. oauth2-proxy) |

**Trade-offs:** Two ingress controllers run on Talos until this is settled. See [open questions](../open-questions.md).

## Nothing exposed directly; public apps go through a Cloudflare tunnel

- **Confidence:** confirmed

**Why:** Nothing should be directly reachable from the internet without a good reason. The tunnel needs no port
forwarding and doesn't expose the home IP.

**Alternatives:** A VPN (Tailscale/WireGuard) hasn't been tried. Some apps are hosted for family, and pointing
them at a web page is much easier than setting up a VPN on their machines. There is no other remote access.

**Trade-offs:** Public access depends on Cloudflare.
