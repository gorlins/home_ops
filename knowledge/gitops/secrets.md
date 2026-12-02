---
type: Platform Component
title: Secrets
description: How secrets are kept in git, encrypted with SOPS + age, and decrypted by Flux and Terraform.
tags: [security, secrets, sops]
generated: { by: "process:claude-code", at: "2026-12-02T18:00:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:28:29Z" }
sources:
  - id: sops-config
    resource: ../../.sops.yaml
  - id: proxmox-tf
    resource: ../../proxmox.tf
---

# Current state

All secrets are encrypted with a **single age key** (configured in [`.sops.yaml`](../../.sops.yaml)):

| Pattern | What's encrypted | Read by |
|---------|------------------|---------|
| `*.sops.yaml` | Only `data` / `stringData` of Kubernetes Secrets | Flux, using the `sops-age` secret in `flux-system` |
| `*.enc.yaml` | The whole file | Terraform, via the `carlpett/sops` provider. It uses an `ephemeral` resource where possible so values stay out of state |

The key file (`age.key`) is gitignored and backed up in LastPass. Loading it into a new cluster is covered in [`NOTES.md`](../../NOTES.md).

What each secret grants and how to revoke it is in [Secret inventory](../security/secret-inventory.md).

# Decisions

## Use SOPS + age for secrets in git

- **Confidence:** confirmed

**Why:** No extra service has to be running before the cluster can start. Changes show up in PRs as ciphertext.

**Alternatives:** External Secrets with a vault (1Password, Bitwarden, Vault) adds a runtime
dependency at bootstrap. Sealed Secrets ties secrets to one cluster's key, which makes rebuilds harder.

**Trade-offs:** The age key is a single point of failure. It is backed up in LastPass.

## Split the age key: one for Flux, one for infrastructure

- **Proposed:** 2026-12-02 (security review) · **Confidence:** inferred · **Status:** not decided

**Why:** The single key is loaded into the cluster as `flux-system/sops-age`. Anyone who can read that Secret can also decrypt
`talos/talsecret.sops.yaml` (the Talos PKI) and `*.enc.yaml` (the Proxmox token, the cloud-init password). A compromised cluster
then becomes a compromised hypervisor. Flux never needs those files.

**How:** Add a second age recipient used only on the admin laptop (backed up in LastPass like the first). In `.sops.yaml`, put
`path_regex` rules for `talos/` and `*.enc.yaml` **before** the general `*.sops.yaml` rule, listing only the infra key. Run
`sops updatekeys` on those files. Then rotate the Proxmox token and the cloud-init password, because the old ciphertext stays in history.
The Talos PKI can't be rotated as easily, so it stays protected mainly by network reachability (see [LAN and VLANs](../networking/lan.md)).

**Trade-offs:** Two keys to back up. Optional: a per-cluster Flux key, so the k3s cluster can't read the Talos cluster's secrets.
