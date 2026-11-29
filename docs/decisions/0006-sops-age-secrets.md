---
id: ADR-0006
title: Encrypt secrets in git with SOPS + age
status: accepted
date: 2026-11-29
tags: [security, secrets]
confidence: inferred
---

# ADR-0006: Encrypt secrets in git with SOPS + age

## Context

Everything should live in git, including secrets, without trusting the git host.

## Decision

Use **SOPS with a single age key** (`.sops.yaml`):

- `*.sops.yaml`: Kubernetes secrets; only `data`/`stringData` are encrypted.
  Flux decrypts them with the `sops-age` secret in `flux-system`.
- `*.enc.yaml`: whole-file encryption for Terraform inputs (`secrets.enc.yaml`,
  `terraform_data_secrets.enc.yaml`), read by the `carlpett/sops` provider.
  Terraform uses an `ephemeral` resource where possible so values stay out of state.

## Alternatives considered

- **External Secrets + a vault (1Password, Bitwarden, Vault)**: adds a runtime
  dependency the cluster needs before it can start. _(inferred)_
- **Sealed Secrets**: tied to one cluster's key, so rebuilding the cluster is harder.

## Consequences

- Good: no extra services; secrets reviewed in PRs as ciphertext.
- Risk: **the age key (`age.key`, gitignored) is a single point of failure.**
  It must be backed up outside the lab. Where it's backed up isn't recorded yet.
