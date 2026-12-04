---
type: Platform Component
title: Secrets
description: How secrets are kept in git, encrypted with SOPS and two age keys (Flux and infra), and decrypted by Flux, Terraform and Ansible.
tags: [security, secrets, sops]
generated: { by: "process:claude-code", at: "2026-12-04T06:00:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:28:29Z" }
sources:
  - id: sops-config
    resource: ../../.sops.yaml
  - id: proxmox-tf
    resource: ../../proxmox.tf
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

What each secret grants and how to revoke it is in [Secret inventory](../security/secret-inventory.md).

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

- **Proposed:** 2026-12-03 (security review) · **Confidence:** inferred · **Status:** not decided

**Why:** Nothing committed may grant access from outside the home network (see [Secret inventory](../security/secret-inventory.md)).
The Cloudflare tunnel token, the B2 key, and possibly the Cloudflare API tokens and Authentik's signing key need a home outside git.

| Option | Fit |
|--------|-----|
| Restrict instead of moving | Cloudflare API tokens can be limited to the home IP, so they can stay in SOPS. Doesn't work for the tunnel token or B2 |
| External Secrets + a password manager (1Password, Bitwarden) | GitOps-friendly. Brings back the runtime dependency at bootstrap that SOPS avoided, but only for these few secrets |
| Secrets created by hand, with a `NOTES.md` runbook | No new service. Not reproducible from git, so a rebuild needs the runbook |

**Trade-offs:** Every option except restricting adds a step to rebuilding a cluster.
