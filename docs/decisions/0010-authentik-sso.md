---
id: ADR-0010
title: Authentik for single sign-on
status: accepted
date: 2026-11-29
tags: [security, identity, sso]
confidence: inferred
---

# ADR-0010: Authentik for single sign-on

## Context

Many apps each with their own login is a security and usability problem.

## Decision

Run **Authentik** in-cluster (CNPG Postgres, exposed on `envoy-external`) as the
OIDC/LDAP identity provider. Gitea uses it as an OAuth source; apps without
auth get Traefik forward-auth (`traefik-authentik` middleware). An LDAP outpost
route exists (`ldap_route.yaml`).

Omni (outside the cluster) uses **Dex** instead, so Omni does not depend on
the cluster it would manage. _(inferred)_

## Alternatives considered

- **Authelia**: lighter, but no full IdP/admin UI. _(inferred)_
- **Keycloak**: heavier. _(inferred)_
- **Dex everywhere**: `clusters/infra/dex` shows Dex was used in the k3s era.

## Consequences

- Authentik is critical. If it's down, SSO logins fail. Keep local admin
  accounts for Gitea, Grafana and Proxmox.
- Forward-auth currently depends on Traefik. An Envoy Gateway `SecurityPolicy`
  (ext-auth/OIDC) would replace it when Traefik goes.
