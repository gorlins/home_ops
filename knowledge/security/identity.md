---
type: Platform Component
title: Identity and SSO
description: Authentik as the identity provider for the Talos cluster's apps, Dex being trialled, and whether a simpler provider would do.
tags: [security, identity, sso, authentik, dex]
generated: { by: "process:claude-code", at: "2026-12-12T05:22:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-11-30T03:34:04Z" }
sources:
  - id: authentik
    resource: ../../kubernetes/apps/authentik
  - id: traefik-authentik
    resource: ../../kubernetes/apps/traefik/traefik/authentik.yaml
  - id: omni-dex
    resource: ../../stacks/omni/dex.yaml
  - id: k3s-dex
    resource: ../../clusters/infra/dex
---

# Current state

- **Authentik** runs in the Talos cluster, with a CloudNativePG database, exposed on `envoy-external`.
  It provides OIDC (Gitea logs in with it) and an LDAP outpost (`ldap_route.yaml`). Apps with no
  login of their own sit behind Traefik forward-auth (the `traefik-authentik` middleware).
- **Dex** is configured for Omni (`stacks/omni`) and in the k3s cluster's shared infra (`clusters/infra/dex`), but it **isn't fully set up yet**.
  I tried it because Omni recommends it.

# Decisions

## Use Authentik as the main identity provider

- **Confidence:** confirmed · **Status:** open to replacing

**Why:** One login for every app, with OIDC, LDAP and forward auth.

**Reconsidering:** I don't need customisable login flows, which are Authentik's main strength. I may move to an
Active Directory (e.g. a Samba AD DC) plus social logins. Then a simpler identity provider could do the job:

| Option | Fit (to verify) |
|--------|-----------------|
| Dex | OIDC broker with LDAP/AD and social-login connectors. No forward auth of its own (pair it with oauth2-proxy). Omni recommends it |
| Authelia | Forward auth + OIDC provider with an LDAP/AD backend. Lighter than Authentik |
| Authentik (current) | Does everything, heaviest to run |

**Exposure matters as much as features.** Authentik is on the public gateway, so its whole surface faces the internet.
It's the most valuable target, because it gates every app. Ways to shrink that, which can be combined
(see [Exposure and threat model](exposure.md)):

| Option | What's public | Notes |
|--------|---------------|-------|
| **Cloudflare Access in front of public hostnames** (recommended first step) | Only Cloudflare's login page (Google/GitHub) | No IdP is reachable from the internet at all. Authentik (or its replacement) can go internal-only. The Flux webhook needs a bypass rule. Mobile apps need service tokens or a bypass (to verify for Immich). Free for up to 50 users |
| **Authentik internal, Dex public** (owner's idea) | Dex: a small, stateless OIDC broker with config in git and no admin UI | Dex federates to social logins, and to Authentik or LDAP on the LAN. Apps still need their own OIDC support, or oauth2-proxy / an Envoy `SecurityPolicy` in front, because Dex doesn't do forward auth |
| Authentik public, admin paths blocked | Login flows only | An `HTTPRoute` on `envoy-external` that leaves out `/if/admin/`. The API (`/api/v3/`) can't be blocked because login flows use it, so this mostly hides the UI. The smallest change, but the least protection |

**Trade-offs:** If the identity provider is down, SSO logins fail. Keep local admin accounts for Gitea, Grafana and Proxmox.
Forward auth currently depends on Traefik (see [Ingress and DNS](../networking/ingress-and-dns.md)).
