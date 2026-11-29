---
id: ADR-0009
title: Envoy Gateway (Gateway API) with split DNS and a Cloudflare tunnel
status: accepted
date: 2026-11-29
tags: [network, ingress, dns]
confidence: inferred
---

# ADR-0009: Envoy Gateway with split DNS and a Cloudflare tunnel

## Context

Some apps are public (Immich, Authentik, the Flux webhook), most are LAN-only.
The home connection shouldn't expose open ports.

## Decision

- **Envoy Gateway** with two Gateways: `envoy-external` and `envoy-internal`.
  Apps attach `HTTPRoute`s to one of them.
- **Public**: Cloudflare Tunnel (`cloudflared`) → `envoy-external`; `external-dns`
  creates Cloudflare records for external routes.
- **LAN**: home DNS conditionally forwards `${SECRET_DOMAIN}` to **k8s-gateway**,
  which resolves to `envoy-internal` (split-horizon DNS).
- **TLS**: cert-manager wildcard cert via Cloudflare DNS-01.

## Alternatives considered

- **Traefik with Ingress**: the earlier setup. Still deployed for Longhorn's UI
  and Authentik forward-auth middleware. Gateway API is the standard going
  forward and the template moved to Envoy. _(inferred)_
- **Port-forwarding + public IP**: rejected to avoid exposing the home IP. _(inferred)_
- **Tailscale/WireGuard for remote access only**: not used. Why not isn't recorded.

## Consequences

- Good: no inbound ports; app exposure is one line (`parentRefs`).
- Cost: two ingress controllers running until Traefik is retired.
- Note: Gatus `external`/`guarded` components probe endpoints from the matching side.
