---
title: Open questions and loose ends
date: 2026-11-29
tags: [backlog]
---

# Open questions and loose ends

Things the repo shows as undecided or half-done. When one gets resolved, write an ADR
(if it was a real decision) and delete the bullet.

## Half-finished migrations

- [ ] **Retire Traefik.** Still serves the Longhorn UI Ingress and the Authentik
      forward-auth middleware. Move them to Envoy Gateway (`HTTPRoute` + `SecurityPolicy`). (ADR-0009, ADR-0010)
- [ ] **Remove k3s/Ansible leftovers**: `inventory.yml`, `ansible.cfg`, `playbooks/`,
      `roles/`, `host_vars/`, `clusters/`. Archive or delete. (ADR-0002)
- [ ] **Remove the unused Talos-via-Terraform path**: `talos.tf`, `modules/talos_cluster`,
      the commented-out block in `main.tf`. (ADR-0003)
- [ ] **Replace the template README** with a short description of this lab that links to `docs/`.
- [ ] Empty files at the repo root: `config_rook_external.sh`, `mtest.yaml`.

## Decisions to make

- [ ] **CoreDNS**: the Flux app and the helmfile bootstrap entry are both commented
      out, so Talos's built-in CoreDNS is in use. If that's intended, delete
      `kubernetes/apps/kube-system/coredns` and record it.
- [ ] **Longhorn vs. ceph-rbd**: is Longhorn still worth running, or can gitea-runner
      and the rest move to `ceph-rbd`? (ADR-0007)
- [ ] **Storage network (10.10.11.0/24, MTU 9000)**: commented out on every worker.
      Adopt or delete.
- [ ] **Omni**: still used for anything? If not, drop `stacks/omni` and `roles/omni`.
- [ ] **Talos disk encryption** with the TPM now that Secure Boot is on. (ADR-0011)
- [ ] **Headlamp**: disabled. Keep or delete?
- [ ] **`cnpg-system/cluster-example`**: a sample cluster that's still deployed?

## Things not recorded anywhere (yet)

- [ ] Where the **age key** is backed up (single point of failure). (ADR-0006)
- [ ] Date of the last **CNPG restore test** and **Longhorn restore test**. (ADR-0008)
- [ ] Physical hardware: Proxmox host models, CPU/RAM, disks, UPS, switch, router.
- [ ] Which host runs each Docker Compose stack and how its data is backed up. (ADR-0016)
- [ ] Where alerts go (Alertmanager receiver, Gatus notifications). (ADR-0014)
- [ ] Remote access strategy for the LAN-only apps (VPN? Tailscale? none?).
