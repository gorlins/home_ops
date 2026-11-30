---
type: Platform Component
title: Secrets
description: How secrets are kept in git, encrypted with SOPS + age, and decrypted by Flux and Terraform.
tags: [security, secrets, sops]
generated: { by: "process:claude-code", at: "2026-11-30T01:45:00Z" }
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

# Decisions

## Use SOPS + age for secrets in git

- **Confidence:** confirmed

**Why:** No extra service has to be running before the cluster can start. Changes show up in PRs as ciphertext.

**Alternatives:** External Secrets with a vault (1Password, Bitwarden, Vault) adds a runtime
dependency at bootstrap. Sealed Secrets ties secrets to one cluster's key, which makes rebuilds harder.

**Trade-offs:** The age key is a single point of failure. It is backed up in LastPass.
