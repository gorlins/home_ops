---
type: Inventory
title: External services
description: Third-party services the homelab depends on, and what each one is used for.
tags: [inventory, cloud]
generated: { by: "process:claude-code", at: "2026-12-20T19:39:09Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T19:37:36Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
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
| AWS (SSM Parameter Store, IAM) | Credentials that work from the internet, read by External Secrets ([Secrets](../gitops/secrets.md)); IAM in `aws.tf` | Existing Kubernetes Secrets keep working; new or changed ones, and a cluster rebuild, wait |
| Ubiquiti cloud (UniFi Teleport) | Remote access for the admin laptop ([Remote access](../networking/remote-access.md)) | Remote access falls back to Tailscale. The LAN is unaffected |
| Tailscale (free personal plan, on trial) | Backup remote access; policy and DNS in `tailscale.tf` | Remote access stays on Teleport. The LAN is unaffected |
| GitHub | This repo, the Flux source, Renovate, CI | Flux stops getting changes. The clusters keep running their last state |
| GitHub (private Ansible repo) | Ansible roles, inventory and Ansible secrets, kept outside this repo. Due to be merged into this repo, with secrets moved to SOPS | Ansible runs can't be reproduced |
