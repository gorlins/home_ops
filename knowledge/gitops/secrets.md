---
type: Platform Component
title: Secrets
description: How secrets are kept in git (SOPS, two age keys) and, for credentials that work from the internet, in AWS SSM Parameter Store via External Secrets.
tags: [security, secrets, sops]
generated: { by: "process:claude-code", at: "2026-12-16T01:10:21Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-16T01:16:14Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-12T04:36:06Z" }
sources:
  - id: sops-config
    resource: ../../.sops.yaml
  - id: proxmox-tf
    resource: ../../proxmox.tf
  - id: aws-tf
    resource: ../../aws.tf
  - id: external-secrets
    resource: ../../kubernetes/apps/external-secrets/external-secrets
---

# Current state

Secrets are encrypted with **two age keys**, chosen by path in [`.sops.yaml`](../../.sops.yaml) (first matching rule wins):

| Key | Pattern | What's encrypted | Read by |
|-----|---------|------------------|---------|
| **Infra** (post-quantum, `age1pq1…`) | `*.enc.yaml` | The whole file | Terraform, via the `carlpett/sops` provider. It uses an `ephemeral` resource where possible so values stay out of state |
| **Infra** | `group_vars/**/*.sops.yaml`, `host_vars/**/*.sops.yaml`, `ansible/**/*.sops.yaml` | The whole file | Ansible: the `community.sops` vars plugin, and the Proxmox inventory's lookup (see [Ansible](../hardware/ansible.md)) |
| **Flux** (classic X25519) | any other `*.sops.yaml` | Only `data` / `stringData` of Kubernetes Secrets | Flux, using the `sops-age` secret in `flux-system` |

The infra key never goes into a cluster. **Exception still to fix:** [`talos/talsecret.sops.yaml`](../../talos/talsecret.sops.yaml)
(the Talos PKI) has no infra rule yet, so it is still encrypted to the Flux key.

Locally, the Flux key alone is in the gitignored `age.flux.key`, and `age.key` (the file `SOPS_AGE_KEY_FILE` points at) holds both
private keys. Both are backed up offline. Only `age.flux.key` may be loaded into a cluster (see [`NOTES.md`](../../NOTES.md)).

Which kind of secret goes where is in [Where secrets go](../security/secret-inventory.md). What each secret grants and how to
revoke it is in a comment where it is defined.

## Credentials that work from the internet: AWS SSM Parameter Store

These don't go in git at all ([decision](../decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md)).
[External Secrets](../../kubernetes/apps/external-secrets/external-secrets) runs in the Talos cluster with one
`ClusterSecretStore`, `aws-ssm`, that reads `/home-ops/kubernetes/*` in Parameter Store. An app adds an `ExternalSecret`
with `key: <name>` and a Flux `dependsOn: external-secrets-stores`.

- **Values** are `SecureString` parameters (default `aws/ssm` key), entered in the AWS console. Never in git or Terraform state.
- **Access:** [`aws.tf`](../../aws.tf) makes one read-only IAM user per cluster, limited to that cluster's path. Its access key
  is created and loaded into the cluster by hand when the cluster is built, and replaced rather than backed up
  ([External Secrets with AWS Parameter Store](external-secrets.md)). Terraform itself uses the admin's own AWS session.
- **If AWS or the internet is unreachable,** existing Kubernetes Secrets stay as they are; only new or changed ones wait.
- **Needed on the LAN is fine:** the Secret External Secrets writes stays in the cluster, so an outage only delays a cluster built from scratch.
- The committed internet credentials move here one app per PR; see the known gaps in
  [Where secrets go](../security/secret-inventory.md). The k3s cluster and Ansible don't read the store yet. The commented-out
  `externalsecret.yaml` files under `observability/` are template leftovers pointing at a `onepassword` store that never existed.

# Decisions

## Use SOPS + age for secrets in git

- **Confidence:** confirmed

**Why:** No extra service has to be running before the cluster can start. Changes show up in PRs as ciphertext.

**Alternatives:** External Secrets with a vault (1Password, Bitwarden, Vault) adds a runtime
dependency at bootstrap. Sealed Secrets ties secrets to one cluster's key, which makes rebuilds harder.

**Trade-offs:** The age keys are a single point of failure, so each needs a backup outside the lab.

## Split the age key: one for Flux, one for infrastructure

- **Decided:** 2026-12-04 (owner) · **Confidence:** confirmed · **Status:** Terraform files moved; the Talos PKI and rotation still to do

**Why:** The Flux key is loaded into the cluster as `flux-system/sops-age`. With one key, anyone who could read that Secret could also
decrypt the Talos PKI and the Terraform secrets (the Proxmox token, the cloud-init password), which Flux never needs (finding 1 in
[Exposure and threat model](../security/exposure.md)).

**How:** A second, infra-only key, used only on the admin laptop. Its rules in `.sops.yaml` come before the general `*.sops.yaml` rule.
`secrets.enc.yaml` and `terraform_data_secrets.enc.yaml` were re-keyed to it on 2026-12-04, and Ansible vars files will use it too.

**Post-quantum infra key:** The infra key is a hybrid ML-KEM-768 + X25519 key (age 1.3). This repo's ciphertext is public forever,
so "harvest now, decrypt later" is a real threat here. age won't mix post-quantum and classic recipients in one file, which suits
a split where each file has exactly one key. The Flux key stays classic, so the cluster's decryption is unchanged.

**Still to do:**
- Add a `talos/` infra rule and re-key `talos/talsecret.sops.yaml`, after checking that `talhelper` can decrypt post-quantum keys.
  The PKI itself can't easily be rotated, so it stays protected mainly by network reachability (see [LAN and VLANs](../networking/lan.md)).
- Rotate the Proxmox Terraform token and the cloud-init user's password. Their old ciphertext in git history is still readable with the Flux key.

**Trade-offs:** Two keys to back up. Every tool that decrypts infra files must support post-quantum age (sops ≥ the release on age 1.3,
the Terraform provider, talhelper). Optional later: a separate Flux key per cluster, so the k3s cluster can't read the Talos cluster's secrets.

**Previously:** One age key for everything, loaded into the cluster for Flux.

## Where credentials that work from the internet live

- [AWS SSM Parameter Store, via External Secrets](../decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md) (2026-12-12)

**Previously:** an open proposal (2026-12-03 security review) listing IP restriction, External Secrets with a password
manager, and runbook-created secrets. The record covers why each was or wasn't chosen.
