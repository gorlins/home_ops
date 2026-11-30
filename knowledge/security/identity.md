---
type: Platform Component
title: Identity and SSO
description: Authentik as the identity provider for the Talos cluster's apps. Dex for Omni and the k3s cluster.
tags: [security, identity, sso, authentik, dex]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: authentik
    resource: https://github.com/gorlins/home_ops/tree/main/kubernetes/apps/authentik
  - id: traefik-authentik
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/traefik/traefik/app/authentik.yaml
  - id: omni-dex
    resource: https://github.com/gorlins/home_ops/blob/main/stacks/omni/dex.yaml
  - id: k3s-dex
    resource: https://github.com/gorlins/home_ops/tree/main/clusters/infra/dex
---

# Current state

- **Authentik** runs in the Talos cluster, with a CloudNativePG database, exposed on `envoy-external`.
  It provides OIDC (Gitea logs in with it) and an LDAP outpost (`ldap_route.yaml`). Apps with no
  login of their own sit behind Traefik forward-auth (the `traefik-authentik` middleware).
- **Dex** provides OIDC for Omni (`stacks/omni`) and is deployed in the k3s cluster's shared infra (`clusters/infra/dex`).

# Decisions

## Use Authentik as the main identity provider

- **Confidence:** inferred

**Why:** One login for every app, with a full admin UI, OIDC, LDAP and forward-auth.

**Alternatives:** Authelia is lighter but has no full identity provider or admin UI. Keycloak is heavier.

**Trade-offs:** If Authentik is down, SSO logins fail. Keep local admin accounts for Gitea, Grafana and Proxmox.
Forward-auth currently depends on Traefik. An Envoy Gateway `SecurityPolicy` (ext-auth or OIDC) would
replace it once Traefik is retired.

## Use Dex for Omni

- **Confidence:** inferred

**Why:** Omni lives outside the cluster it would manage, so its login can't depend on Authentik running in that cluster.
