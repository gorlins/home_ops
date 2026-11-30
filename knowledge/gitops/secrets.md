---
type: Platform Component
title: Secrets
description: How secrets are kept in git, encrypted with SOPS + age, and decrypted by Flux and Terraform.
tags: [security, secrets, sops]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: sops-config
    resource: https://github.com/gorlins/home_ops/blob/main/.sops.yaml
  - id: proxmox-tf
    resource: https://github.com/gorlins/home_ops/blob/main/proxmox.tf
---

# Current state

All secrets are encrypted with a **single age key** (configured in [`.sops.yaml`](https://github.com/gorlins/home_ops/blob/main/.sops.yaml)):

| Pattern | What's encrypted | Read by |
|---------|------------------|---------|
| `*.sops.yaml` | Only `data` / `stringData` of Kubernetes Secrets | Flux, using the `sops-age` secret in `flux-system` |
| `*.enc.yaml` | The whole file | Terraform, via the `carlpett/sops` provider. It uses an `ephemeral` resource where possible so values stay out of state |

The key file (`age.key`) is gitignored. Loading it into a new cluster is covered in [`NOTES.md`](https://github.com/gorlins/home_ops/blob/main/NOTES.md).

# Decisions

## Use SOPS + age for secrets in git

- **Confidence:** inferred

**Why:** No extra service has to be running before the cluster can start. Changes show up in PRs as ciphertext.

**Alternatives:** External Secrets with a vault (1Password, Bitwarden, Vault) adds a runtime
dependency at bootstrap. Sealed Secrets ties secrets to one cluster's key, which makes rebuilds harder.

**Trade-offs:** **The age key is a single point of failure.** Where it's backed up isn't recorded yet.
