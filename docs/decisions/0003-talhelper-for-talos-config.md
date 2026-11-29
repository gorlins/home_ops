---
id: ADR-0003
title: Generate Talos machine config with talhelper
status: accepted
date: 2026-11-29
tags: [talos, tooling]
confidence: inferred
---

# ADR-0003: Generate Talos machine config with talhelper

## Context

Talos machine configs need to be generated, patched per role/node, and applied.
Three approaches were tried in this repo:

1. **talhelper** (`talos/talconfig.yaml` + `talos/patches/`), from the onedr0p cluster template.
2. **Terraform `siderolabs/talos` provider** (`modules/talos_cluster`, `talos.tf`), with
   the module call commented out in `main.tf`.
3. **Omni** (self-hosted in `stacks/omni` with Dex for OIDC).

## Decision

talhelper is the source of truth. Secrets live in `talos/talsecret.sops.yaml`;
generated configs in `talos/clusterconfig/` are gitignored.

## Alternatives considered

- **Terraform talos provider**: one tool for VMs and Talos, but importing an
  existing cluster is awkward (see the `terraform import` comment in `main.tf`)
  and a failed apply can leave nodes half-configured. _(inferred)_
- **Omni**: nice UI and lifecycle management, but it's another stateful service
  to keep alive, and it would own the cluster. _(inferred: whether Omni is still
  used for anything should be confirmed)_

## Consequences

- Good: plain files, matches upstream template docs, easy per-node patches.
- Cost: applying config is a manual step outside GitOps.
- Follow-up: decide whether to delete `modules/talos_cluster`, `talos.tf`, and the Omni stack.
