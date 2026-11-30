---
type: Inventory
title: External services
description: Third-party services the homelab depends on, and what each one is used for.
tags: [inventory, cloud]
generated: { by: "process:claude-code", at: "2026-11-30T01:45:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:29:12Z" }
sources:
  - id: cnpg-objectstore
    resource: ../../kubernetes/components/cnpg-backup/backblaze/object_store.yaml
  - id: longhorn
    resource: ../../kubernetes/apps/longhorn-system/longhorn/helmrelease.yaml
  - id: main-tf
    resource: ../../main.tf
---

# External services

| Service | Used for | If it disappears |
|---------|----------|------------------|
| Cloudflare | DNS for `${SECRET_DOMAIN}`, the tunnel for public ingress, DNS-01 certificate challenges | Public access and certificate renewals stop. LAN access keeps working until certificates expire |
| Backblaze B2 (`us-west-000`) | Off-site backups: CloudNativePG (`/cnpg`), Longhorn (`/longhorn`) | No off-site copy. The running system is unaffected |
| HCP Terraform (org `soybagel`) | Terraform state for the Proxmox templates | Terraform can't plan or apply |
| GitHub | This repo, the Flux source, Renovate, CI | Flux stops getting changes. The clusters keep running their last state |
| GitHub (private Ansible repo) | Ansible roles, inventory and Ansible secrets, kept outside this repo. Due to be merged into this repo, with secrets moved to SOPS | Ansible runs can't be reproduced |
| LastPass | Backup of the SOPS age key | Losing both it and the local copy makes every encrypted file unreadable |
