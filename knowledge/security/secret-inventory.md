---
type: Inventory
title: Secret inventory
description: Every credential committed to this public repo, whether it works from the internet, how to revoke it, and the scope it should have.
tags: [security, secrets, sops, inventory]
status: draft
generated: { by: "process:claude-code", at: "2026-12-16T00:48:13Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-12T04:43:41Z", x-home-ops-via: pr }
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

**This page is public.** It names each secret, never its value. What can be read from the repo is noted. A token's actual scope
and restrictions in the live system are tracked privately (see [Exposure and threat model](exposure.md)).

**The rule:** nothing committed, even encrypted, may grant access from the public internet. SOPS is a second layer behind
network access, not the only one. A credential that works from the internet is raised as an issue, rotated, and moved out of
the repo, or restricted so it only works from the home network.

Key names are readable in the repo because SOPS only encrypts `data` / `stringData`.

## Committed to git (SOPS + age)

"From the internet?" asks whether someone holding the value, anywhere, could use it without first getting into the home network.

| File | What it is | From the internet? | How to revoke | Target scope |
|------|------------|--------------------|---------------|--------------|
| [`clusters/infra/cert-manager`](../../clusters/infra/cert-manager/secret.sops.yaml) | DNS-01 API token (k3s) | **Yes.** The home IP isn't static, so it can't be IP-restricted | Revoke the API token | **Move out** once the k3s cluster runs External Secrets |
| [`gitea/authentik.sops.yaml`](../../kubernetes/apps/gitea/gitea/authentik.sops.yaml), [`headlamp/oidc.sops.yaml`](../../kubernetes/apps/kube-system/headlamp/oidc.sops.yaml) | OIDC client credentials | Only alongside a user's login, and only while Authentik is public | Regenerate in Authentik | One client. Resolved if Authentik goes internal |
| [`flux-instance`](../../kubernetes/apps/flux-system/flux-instance/secret.sops.yaml) | GitHub webhook HMAC secret | Yes, but it can only trigger a reconcile of the public repo | Change it in GitHub and the repo | Proposed exception (see below) |
| [`talos/talsecret.sops.yaml`](../../talos/talsecret.sops.yaml) | Talos machine secrets (cluster CAs, signing keys, bootstrap tokens) | No. The Talos and Kubernetes APIs are LAN-only | Can't be revoked. Needs CA rotation (`talosctl rotate-ca`); the etcd CA can't be rotated in place | Usable only from the management network |
| [`secrets.enc.yaml`](../../secrets.enc.yaml) | Proxmox API token for Terraform. Infra key since 2026-12-04; older history is under the Flux key | No. Proxmox is LAN-only | Delete the token in Proxmox | A dedicated user, a privilege-separated token, only the roles Terraform needs |
| [`terraform_data_secrets.enc.yaml`](../../terraform_data_secrets.enc.yaml) | Cloud-init user for templated VMs. Infra key since 2026-12-04; older history is under the Flux key | No | Change it on every VM built since | SSH public keys only. No password login over SSH |
| `ansible/inventory/host_vars/komodo.sops.yaml`, `group_vars/tag_komodo_agent.sops.yaml` (owner creates them) | Komodo Core's database password, JWT and webhook secrets; the agents' privileged onboarding key | No. Komodo is LAN-only | Change the JWT/webhook secrets and restart Core; delete the onboarding key in Komodo. The database password must be changed in Mongo first | Infra key only |
| [`gitea-runner`](../../kubernetes/apps/gitea-runner/runner/secret.sops.yaml) | Runner registration token (instance-level) | No. Gitea is LAN-only | Reset it in Gitea admin | Org or repo level rather than instance |
| [`grafana`](../../kubernetes/apps/observability/grafana/secret.sops.yaml) | Grafana admin user | No | Change the password | Break-glass only; daily use through SSO |
| [`flux-system/sops-age.sops.yaml`](../../kubernetes/apps/flux-system/sops-age.sops.yaml) | The age private key for Flux | Decrypts the Kubernetes rows above and, until it moves, the Talos PKI. Not the Terraform files since 2026-12-04 | Can't be revoked, only replaced. History stays readable with the old key | Only the files Flux needs (see [Secrets](../gitops/secrets.md)) |
| [`cluster-secrets`](../../kubernetes/components/common/sops/cluster-secrets.sops.yaml), [`default/config`](../../kubernetes/apps/default/config/config.sops.yaml) | `SECRET_DOMAIN` | Not a credential | n/a | Not a secret (public in CT logs and DNS). The name and encryption come from the upstream template; it could be a plain variable |
| `archived/` | Credentials of retired apps (Rook dashboard, Superset) | No | Revoke upstream if still live | Delete once the apps are gone for good |

The Omni Dex client secret is a plaintext placeholder in [`stacks/omni/dex.yaml`](../../stacks/omni/dex.yaml) (see the findings in
[Exposure and threat model](exposure.md)).

## In AWS Parameter Store (External Secrets)

These work from the internet, so they are not in git. Each app reads `/home-ops/kubernetes/<parameter>` through an
`ExternalSecret` ([decision](../decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md)). Their old values are still in git history (encrypted to the Flux key), so each was replaced
with a new credential when it moved, and the old one revoked.

| Parameter | What it is | How to revoke | Target scope |
|-----------|------------|---------------|--------------|
| `cloudflare-tunnel` ([`network/cloudflare-tunnel`](../../kubernetes/apps/network/cloudflare-tunnel/externalsecret.yaml)) | Cluster tunnel token. Anyone holding it can run a connector and answer requests for the public hostnames | Refresh the tunnel token in Cloudflare | One tunnel |
| `cloudflare-dns` ([`network/cloudflare-dns`](../../kubernetes/apps/network/cloudflare-dns/externalsecret.yaml)) | external-dns API token | Revoke the API token | `Zone:DNS:Edit` on one zone |
| `cert-manager` ([`cert-manager`](../../kubernetes/apps/cert-manager/cert-manager/externalsecret.yaml)) | DNS-01 API token (Talos cluster) | Revoke the API token | `Zone:DNS:Edit` on one zone |
| `traefik-cloudflare` ([`traefik`](../../kubernetes/apps/traefik/traefik/externalsecret.yaml)) | Traefik ACME DNS-01 | Revoke the token | A scoped `CF_DNS_API_TOKEN`, not a Global API Key; or retire with Traefik |
| `backblaze` ([`components/cnpg-backup/backblaze`](../../kubernetes/components/cnpg-backup/backblaze/externalsecret.yaml)) | B2 key for CNPG and Longhorn backups | Delete the key in B2 | One bucket, no `deleteFiles`, Object Lock or versioning on the bucket |
| `authentik` ([`authentik`](../../kubernetes/apps/authentik/authentik/externalsecret.yaml)) | Authentik secret key. It signs cookies, and Authentik's API accepts it as the embedded outpost's token, which can read signing keys and provider settings | Change it and restart (all sessions end) | n/a |

Not committed: CloudNativePG app credentials, Longhorn and Rook internals (generated in-cluster), the secrets the Compose stacks
keep on their hosts, cephx keys (Ansible reads each host's key from the Ceph cluster at run time), and S3 keys for Ceph RGW users (generated by RGW,
read with `radosgw-admin user info` when a client needs them), and the External Secrets IAM key
(`external-secrets/aws-ssm-credentials`: read-only on the cluster's Parameter Store path, works from the internet, made by hand
per [External Secrets with AWS Parameter Store](../gitops/external-secrets.md) and replaced rather than backed up; revoke by deleting the access key in IAM). Flux pulls this public repo with **no credential**, so there is no deploy key. The flip side is that push access
to `main` is cluster-admin.

# Decisions

## Nothing committed grants access from outside the home network

- **Decided:** 2026-12-03 (owner, PR review) · **Confidence:** confirmed · **Status:** several credentials still to move (rows marked **Yes** above)

**Why:** The repo is public and git history is permanent. SOPS protects the values only as long as the age key stays private.
If every committed credential only works from inside the home network, a leaked age key gains nothing on its own. An attacker
would also have to get onto the network, and the encryption becomes a second layer rather than the only one.

**How:** A credential that works from the internet is raised as an issue, rotated, and stored outside the repo, or restricted
(for example, a Cloudflare token limited to the home IP) so it no longer works from outside. Rotation matters as well as removal,
because the old ciphertext stays in history. Moved credentials live in AWS SSM Parameter Store, read through External Secrets ([decision](../decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md)).

**Proposed exception:** The Flux webhook HMAC secret works from the internet, but it can only trigger a reconcile of a public repo.

**Previously:** "Commit only revocable, scoped credentials" (2026-12-02). Dropped because a revocable token can still be used from
anywhere until someone notices the leak.

**How to check a new secret:** Before committing it, add its row here. If it works from the internet, store it elsewhere.
