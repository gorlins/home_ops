---
type: Platform Component
title: Ansible
description: How non-Talos hosts are configured with Ansible, and how the inventory combines static bare metal with Proxmox VMs discovered by tag.
tags: [ansible, inventory, proxmox, iac]
generated: { by: "process:claude-code", at: "2026-12-04T06:00:00Z" }
sources:
  - id: ansible-dir
    resource: ../../ansible
  - id: ansible-cfg
    resource: ../../ansible.cfg
  - id: sops-config
    resource: ../../.sops.yaml
---

# Current state

Ansible configures every host that isn't Talos: the Proxmox hosts, the backup server, the k3s cluster on MicroOS,
and the Debian/Ubuntu VMs. Everything lives in [`ansible/`](../../ansible), and [`ansible/README.md`](../../ansible/README.md)
covers day-to-day use.

| Inventory source | Holds | Groups |
|------------------|-------|--------|
| [`00-static.yml`](../../ansible/inventory/00-static.yml) | Bare metal (Proxmox hosts, the backup server, `rpi`, `mini`) and the k3s cluster | `bare_metal`, `proxmox`, `k3s_cluster`, ... |
| [`10-pve.proxmox.yml`](../../ansible/inventory/10-pve.proxmox.yml) | Every running Proxmox VM except templates and Talos, from the Proxmox API | `tag_<tag>` per Proxmox tag, `pve_vms` |

The roles and inventory of the old private Ansible repo are still being moved in (see [open questions](../open-questions.md)).
So far only the inventory has moved; roles come over one PR at a time, with their secrets converted to SOPS or moved out of git.

# Decisions

## Static inventory for bare metal, Proxmox tags for VMs

- **Decided:** 2026-12-04 (owner) · **Confidence:** confirmed

**Why:** VMs come and go, and Terraform already creates and tags them in [`proxmox.tf`](../../proxmox.tf). Reading them
from the Proxmox API means a new VM needs no inventory edit, and its tags decide which playbooks apply to it.
Bare metal doesn't change often and Proxmox doesn't know about it, so it stays in a static file.

**How:** Tags are the contract between Terraform and Ansible. Each becomes a group `tag_<tag>`. The inventory token is
read-only and separate from Terraform's. If Proxmox or the token is unavailable, Ansible still runs against the static hosts.

**Trade-offs:** Playbooks for VMs need the Proxmox API to be up. VMs not built by Terraform need their tags set by hand.

**Previously:** One hand-written inventory, split between this repo (`inventory.yml`, k3s only) and the private repo.

## Everything under `ansible/`, with `ansible.cfg` at the root

- **Decided:** 2026-12-04 (owner) · **Confidence:** confirmed

**Why:** The repo root should hold a few top-level tools (Ansible, Terraform, Kubernetes), each easy to run from the top.
Keeping `ansible.cfg` at the root means `ansible-playbook ansible/playbooks/...` works without changing directory.

**Previously:** `inventory.yml`, `roles/`, `playbooks/` and `host_vars/` directly at the repo root.

## Ansible secrets in SOPS, not Ansible Vault

- **Decided:** 2026-12-04 (owner) · **Confidence:** confirmed

**Why:** One encryption tool for the whole repo. Vault ciphertext depends on a password, and is weaker than age once public.
Ansible secrets use the infra age key, so the Flux key in the cluster can't read them (see [Secrets](../gitops/secrets.md)).
The `community.sops` vars plugin decrypts `*.sops.yaml` in `group_vars/` and `host_vars/`. Credentials that work from the
internet stay out of git entirely (see [Secret inventory](../security/secret-inventory.md)).

**Previously:** Ansible Vault, in the private repo.
