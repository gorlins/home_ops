---
type: Inventory
title: Secret inventory
description: Every credential committed to this public repo or kept on hosts, what it grants, how to revoke it, and how far its scope is known.
tags: [security, secrets, sops, inventory]
status: draft
generated: { by: "process:claude-code", at: "2026-12-02T18:00:00Z" }
sources:
  - id: sops-config
    resource: ../../.sops.yaml
  - id: talsecret
    resource: ../../talos/talsecret.sops.yaml
  - id: tf-secrets
    resource: ../../secrets.enc.yaml
  - id: tf-data-secrets
    resource: ../../terraform_data_secrets.enc.yaml
  - id: stacks
    resource: ../../stacks
---

# Secret inventory

The goal (see [Exposure and threat model](exposure.md)): if the age key leaked tomorrow, every committed credential
should either be **revocable in minutes and narrowly scoped**, or **useless without network access to the LAN**.

This lists **what** each secret is, never its value. Key names are readable in the repo because SOPS only encrypts
`data` / `stringData`. Fill in the **Scope** column as you check each token. `?` means unknown.

## Committed to git (SOPS + age)

| File | Grants | Revocable? | Scope | Blast radius if leaked |
|------|--------|------------|-------|------------------------|
| [`components/common/sops/sops-age.sops.yaml`](../../kubernetes/components/common/sops/sops-age.sops.yaml) | The age private key (encrypted with itself, so committing it adds nothing) | **No.** Can only be replaced, and history stays readable with the old key | Everything | Every row below, history included |
| [`talos/talsecret.sops.yaml`](../../talos/talsecret.sops.yaml) | Talos machine secrets: OS, Kubernetes, etcd and aggregator CAs, ServiceAccount signing key, bootstrap and trustd tokens | **No.** Needs CA rotation (`talosctl rotate-ca`), and etcd's CA can't be rotated in place | Whole Talos cluster | Root on every Talos node and cluster-admin, **if** the attacker can reach :50000 / :6443 |
| [`secrets.enc.yaml`](../../secrets.enc.yaml) | Proxmox API endpoint and token | Yes, delete the token in Proxmox | ? User, privilege separation, roles | Up to full control of every VM and the Ceph storage, if the endpoint is reachable |
| [`terraform_data_secrets.enc.yaml`](../../terraform_data_secrets.enc.yaml) | Cloud-init user, password and SSH keys for VMs built from templates | Only by changing it on every VM built since | ? Are `keys` public keys only? Is password SSH disabled? | A login on every templated VM (NAS, Komodo, k3s nodes), if reachable |
| [`network/cloudflare-tunnel`](../../kubernetes/apps/network/cloudflare-tunnel/app/secret.sops.yaml) `TUNNEL_TOKEN` | Run a connector for the cluster tunnel | Yes, refresh the tunnel token | One tunnel | An attacker's connector can **answer requests for your public hostnames** (phishing or credential capture on your own domain) |
| [`network/cloudflare-dns`](../../kubernetes/apps/network/cloudflare-dns/app/secret.sops.yaml) `api-token` | external-dns | Yes | ? Should be `Zone:DNS:Edit` on one zone | Redirect any hostname, get certificates for the domain |
| [`cert-manager`](../../kubernetes/apps/cert-manager/cert-manager/app/secret.sops.yaml) and [`clusters/infra/cert-manager`](../../clusters/infra/cert-manager/secret.sops.yaml) `api-token` | DNS-01 challenges (Talos and k3s) | Yes | ? Same token, or one each? | As above |
| [`traefik/cloudflare.sops.yaml`](../../kubernetes/apps/traefik/traefik/app/cloudflare.sops.yaml) `CF_API_EMAIL`, `CF_DNS_API_TOKEN` | Traefik ACME | Yes | ? The email suggests a **Global API Key**, which can do anything on the account | Possibly the whole Cloudflare account, tunnels and Access policies included |
| [`components/cnpg-backup/backblaze`](../../kubernetes/components/cnpg-backup/backblaze/backup-creds.sops.yaml) | B2 key for CNPG **and** Longhorn backups | Yes | ? One bucket? Can it delete? | Read every database backup (Authentik users and hashes, Immich, Gitea). Delete off-site backups unless Object Lock is on |
| [`authentik/secret.sops.yaml`](../../kubernetes/apps/authentik/authentik/secret.sops.yaml) `secret_key` | Authentik's signing key for cookies and tokens | Rotatable (change it and restart; all sessions end) | Authentik | Possibly forged sessions on a **public** identity provider |
| [`gitea-runner`](../../kubernetes/apps/gitea-runner/runner/app/secret.sops.yaml) `token` | **Instance-level** runner registration | Yes, reset in Gitea admin | Every repo on the instance | Register a rogue runner that receives jobs, and their secrets. Needs LAN access to Gitea |
| [`gitea/authentik.sops.yaml`](../../kubernetes/apps/gitea/gitea/authentik.sops.yaml), [`headlamp/oidc.sops.yaml`](../../kubernetes/apps/kube-system/headlamp/oidc.sops.yaml) | OIDC client ID and secret | Yes, in Authentik | One client | Low: impersonate the client in an OIDC flow |
| [`grafana`](../../kubernetes/apps/observability/grafana/app/secret.sops.yaml) | Grafana admin user and password | Rotatable | Grafana (internal) | Low. Better: SSO plus a break-glass admin |
| [`flux-instance`](../../kubernetes/apps/flux-system/flux-instance/app/secret.sops.yaml) `token` | GitHub webhook HMAC secret | Yes | Trigger a reconcile | Negligible |
| [`cluster-secrets`](../../kubernetes/components/common/sops/cluster-secrets.sops.yaml), [`default/config`](../../kubernetes/apps/default/config/config.sops.yaml) | `SECRET_DOMAIN` | n/a | n/a | Not a secret (public in CT logs and DNS) |
| `archived/` rook dashboard password, superset key | Old apps | n/a | n/a | Check they're dead. The ciphertext stays in history either way |

Generated, not committed: CloudNativePG app credentials, Longhorn and Rook internals.
Flux pulls this public repo over HTTPS with **no credential**, so there is no deploy key to leak. The flip side is that
**write access to `main` is cluster-admin** (see [Exposure](exposure.md), finding 13).

## Kept on hosts (not in git)

| Where | Secret | Notes |
|-------|--------|-------|
| Docker host, [`stacks/cloudflared`](../../stacks/cloudflared/docker-compose.yml) | `TUNNEL_TOKEN` for the second tunnel | Its routes are in the Cloudflare dashboard, not git |
| [`stacks/omni`](../../stacks/omni) | `CLOUDFLARE_API_TOKEN`, Dex `DEX_USER_PASSWORD`, Omni's private key (`omni.asc`), TLS keys | Dex's Omni client secret is a **plaintext placeholder** in `dex.yaml` |
| [`stacks/nextcloud_aio`](../../stacks/nextcloud_aio/docker-compose.yml) | `CLOUDFLARE_API_TOKEN` | |
| Admin laptop | `age.key`, `talosconfig`, `kubeconfig`s | Gitignored |
| LastPass | Age key backup | The single copy that matters if the laptop is lost |
| Private Ansible repo | Ansible secrets | Due to move to SOPS (see [open questions](../open-questions.md)) |

# Decisions

## Commit only revocable, scoped credentials

- **Decided:** 2026-12-02 (goal stated by owner) · **Confidence:** confirmed · **Status:** gaps listed above

**Why:** The repo is public and git history is permanent. SOPS protects the values only as long as the age key stays private.
An app token that can be revoked and does one thing turns a key leak into an afternoon of rotation instead of a rebuild.

**Exceptions:** The Talos PKI and the age key can't be revoked. They are kept useful only from the LAN, and ideally under a
separate age key that never enters a cluster (see [Secrets](../gitops/secrets.md)).

**How to check a new secret:** Before committing, write its row here. What does it grant, how do you revoke it, and what is its scope?
If the answer is "everything" or "can't revoke", find a narrower credential first.
