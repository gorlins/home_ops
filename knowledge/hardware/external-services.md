---
type: Inventory
title: External services
description: Third-party services the homelab depends on, and what each one is used for.
tags: [inventory, cloud]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: cnpg-objectstore
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/components/cnpg-backup/backblaze/object_store.yaml
  - id: longhorn
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/apps/longhorn-system/longhorn/helmrelease.yaml
  - id: main-tf
    resource: https://github.com/gorlins/home_ops/blob/main/main.tf
---

# External services

| Service | Used for | If it disappears |
|---------|----------|------------------|
| Cloudflare | DNS for `${SECRET_DOMAIN}`, the tunnel for public ingress, DNS-01 certificate challenges | Public access and certificate renewals stop. LAN access keeps working until certificates expire |
| Backblaze B2 (`us-west-000`) | Off-site backups: CloudNativePG (`/cnpg`), Longhorn (`/longhorn`) | No off-site copy. The running system is unaffected |
| HCP Terraform (org `soybagel`) | Terraform state for the Proxmox templates | Terraform can't plan or apply |
| GitHub | This repo, the Flux source, Renovate, CI | Flux stops getting changes. The clusters keep running their last state |
