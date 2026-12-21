---
type: Platform Component
title: Ingress and DNS
description: How traffic reaches apps. Envoy Gateway with internal and external Gateways, a Cloudflare tunnel, split DNS (UniFi records, then k8s-gateway as fallback), and cert-manager.
tags: [network, ingress, dns, gateway-api]
generated: { by: "process:claude-code", at: "2026-12-21T15:25:37Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T19:37:36Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-13T05:48:02Z", x-home-ops-via: pr }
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
| LAN DNS | The UniFi gateway answers its own records first (hosts and VMs, e.g. `docker`, and non-HTTP services) and forwards the rest of `${SECRET_DOMAIN}` to k8s-gateway (a Forward Domain record, since 2026-12-13). Names that exist only in public DNS, the apex included, don't resolve on the LAN unless UniFi has a record for them |
| k8s-gateway | At 10.10.10.2, answers for `${SECRET_DOMAIN}` from the Talos cluster: each HTTPRoute resolves to its Gateway's address (`envoy-internal` 10.10.10.3, `envoy-external` 10.10.10.4), so apps need no hand-made record, and LAN clients reach public apps without going through Cloudflare. Annotated LoadBalancer Services (`coredns.io/hostname`) resolve too. Covers the Talos cluster only; k3s apps still need records |
| cert-manager | Wildcard certificate via Cloudflare DNS-01 |
| Traefik | Still runs only for forward auth (Authentik middleware) and the Longhorn UI Ingress |

Public today: Immich, Authentik, the Flux webhook, and Komodo's webhook, through the Compose stacks' tunnel
([decision](../decisions/2026-12-21-komodo-gitops-by-webhook.md)). Everything else (Grafana, Gitea, Gatus, ...) is internal only.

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

**Alternatives:** A VPN for the apps themselves. Some apps are hosted for family, and pointing them at a web page is
much easier than setting up a VPN on their machines. The owner's own remote access to internal apps does go over a VPN
([Remote access](remote-access.md), [decision](../decisions/2026-12-20-remote-access-through-unifi-teleport.md)).

**Previously:** "A VPN hasn't been tried. There is no other remote access." (until 2026-12-20)

**Trade-offs:** Public access depends on Cloudflare.
