---
id: ADR-0013
title: Terraform (bpg/proxmox) for Proxmox VM templates
status: accepted
date: 2026-11-29
tags: [iac, terraform, proxmox]
confidence: inferred
---

# ADR-0013: Terraform for Proxmox VM templates

## Context

Building cloud-image VM templates by hand on Proxmox is tedious and can't be reproduced.

## Decision

Use Terraform with the **bpg/proxmox** provider (`proxmox.tf`, `modules/proxmox/*`)
to download cloud images into shared storage (`cephfs`/`cephy`), build templates
(Ubuntu, Debian, MicroOS), and push a cloud-init vendor snippet that installs
`qemu-guest-agent`. State is in HCP Terraform (org `soybagel`). Secrets come from SOPS.

## Consequences

- Good: templates can be rebuilt; image checksums are pinned and Renovate-able.
- Note: Talos VMs themselves aren't (fully) managed here. See ADR-0003.
