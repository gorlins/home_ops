---
type: Inventory
title: Secret inventory
description: Every credential committed to this public repo, what it is for, how to revoke it, and the scope it should have.
tags: [security, secrets, sops, inventory]
status: draft
generated: { by: "process:claude-code", at: "2026-12-02T19:00:00Z" }
sources:
  - id: sops-config
    resource: ../../.sops.yaml
  - id: talsecret
    resource: ../../talos/talsecret.sops.yaml
  - id: tf-secrets
    resource: ../../secrets.enc.yaml
  - id: tf-data-secrets
    resource: ../../terraform_data_secrets.enc.yaml
---

# Secret inventory

**This page is public.** It names each secret and the scope it **should** have. It never holds values. What can be read from
the repo is noted, but a token's actual scope and permissions in the live system are not. Those gaps are tracked privately
(see [Exposure and threat model](exposure.md)).

The goal: if the age key leaked tomorrow, every committed credential would be either **revocable in minutes and narrowly scoped**,
or **useless without network access to the LAN**. Key names are readable in the repo because SOPS only encrypts `data` / `stringData`.

## Committed to git (SOPS + age)

| File | What it is | How to revoke | Target scope |
|------|------------|---------------|--------------|
| [`components/common/sops/sops-age.sops.yaml`](../../kubernetes/components/common/sops/sops-age.sops.yaml) | The age private key for Flux | Can't be revoked, only replaced. History stays readable with the old key | Only the files Flux needs (see [Secrets](../gitops/secrets.md)) |
| [`talos/talsecret.sops.yaml`](../../talos/talsecret.sops.yaml) | Talos machine secrets (cluster CAs, signing keys, bootstrap tokens) | Can't be revoked. Needs CA rotation (`talosctl rotate-ca`); the etcd CA can't be rotated in place | Usable only from the management network |
| [`secrets.enc.yaml`](../../secrets.enc.yaml) | Proxmox API token for Terraform | Delete the token in Proxmox | A dedicated user, a privilege-separated token, and only the roles Terraform needs for templates and VMs |
| [`terraform_data_secrets.enc.yaml`](../../terraform_data_secrets.enc.yaml) | Cloud-init user for templated VMs | Change it on every VM built since | SSH public keys only. No password login over SSH |
| [`network/cloudflare-tunnel`](../../kubernetes/apps/network/cloudflare-tunnel/app/secret.sops.yaml) | Cluster tunnel token | Refresh the tunnel token in Cloudflare | One tunnel |
| [`network/cloudflare-dns`](../../kubernetes/apps/network/cloudflare-dns/app/secret.sops.yaml) | external-dns | Revoke the API token | `Zone:DNS:Edit` on one zone, IP-restricted where possible |
| [`cert-manager`](../../kubernetes/apps/cert-manager/cert-manager/app/secret.sops.yaml), [`clusters/infra/cert-manager`](../../clusters/infra/cert-manager/secret.sops.yaml) | DNS-01 challenges (Talos, k3s) | Revoke the API token | As above, one token per cluster |
| [`traefik/cloudflare.sops.yaml`](../../kubernetes/apps/traefik/traefik/app/cloudflare.sops.yaml) | Traefik ACME | Revoke the API token | As above. Scoped API tokens only, never the account-wide Global API Key |
| [`components/cnpg-backup/backblaze`](../../kubernetes/components/cnpg-backup/backblaze/backup-creds.sops.yaml) | B2 key for CNPG and Longhorn backups | Delete the key in B2 | One bucket, no `deleteFiles`. Object Lock or versioning on the bucket |
| [`authentik/secret.sops.yaml`](../../kubernetes/apps/authentik/authentik/secret.sops.yaml) | Authentik signing key | Change it and restart (all sessions end) | Authentik only |
| [`gitea-runner`](../../kubernetes/apps/gitea-runner/runner/app/secret.sops.yaml) | Runner registration token | Reset it in Gitea admin | The narrowest level that works (repo or org rather than instance) |
| [`gitea/authentik.sops.yaml`](../../kubernetes/apps/gitea/gitea/authentik.sops.yaml), [`headlamp/oidc.sops.yaml`](../../kubernetes/apps/kube-system/headlamp/oidc.sops.yaml) | OIDC client credentials | Regenerate in Authentik | One client |
| [`grafana`](../../kubernetes/apps/observability/grafana/app/secret.sops.yaml) | Grafana admin user | Change the password | Break-glass only; daily use through SSO |
| [`flux-instance`](../../kubernetes/apps/flux-system/flux-instance/app/secret.sops.yaml) | GitHub webhook HMAC secret | Change it in both places | Triggers a reconcile only |
| [`cluster-secrets`](../../kubernetes/components/common/sops/cluster-secrets.sops.yaml), [`default/config`](../../kubernetes/apps/default/config/config.sops.yaml) | `SECRET_DOMAIN` | n/a | Not a secret (public in CT logs and DNS) |
| `archived/` | Credentials of retired apps | Revoke them upstream | Delete once the apps are gone for good |

Observations from config: the Traefik secret's `CF_API_EMAIL` key suggests a Global API Key; the Gitea runner token is instance-level;
the Omni Dex client secret is a plaintext placeholder in [`stacks/omni/dex.yaml`](../../stacks/omni/dex.yaml). See the findings in
[Exposure and threat model](exposure.md).

Not committed: CloudNativePG app credentials, Longhorn and Rook internals (generated in-cluster), and the secrets the Compose stacks
keep on their hosts. Flux pulls this public repo with **no credential**, so there is no deploy key. The flip side is that push access
to `main` is cluster-admin.

# Decisions

## Commit only revocable, scoped credentials

- **Decided:** 2026-12-02 (goal stated by owner) · **Confidence:** confirmed

**Why:** The repo is public and git history is permanent. SOPS protects the values only as long as the age key stays private.
An app token that can be revoked and does one thing turns a key leak into an afternoon of rotation instead of a rebuild.

**Exceptions:** The Talos PKI and the age key can't be revoked. They are kept useful only from the LAN, and ideally under a
separate age key that never enters a cluster (see [Secrets](../gitops/secrets.md)).

**How to check a new secret:** Before committing it, add its row here with a target scope. If the only credential available
is "everything" or "can't revoke", find a narrower one first.
