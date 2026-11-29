---
id: ADR-0002
title: Run Kubernetes on Talos Linux VMs on Proxmox (replacing k3s on MicroOS)
status: accepted
date: 2026-11-29
tags: [kubernetes, talos, proxmox, os]
confidence: inferred
supersedes: k3s-on-microos (never recorded)
---

# ADR-0002: Run Kubernetes on Talos Linux VMs on Proxmox

## Context

The first cluster was k3s on openSUSE MicroOS (`uk3s-1..3` + `mini`), installed
by Ansible (`inventory.yml`, `playbooks/k3s/`, `roles/k3s_*`) with kube-vip and
Flux manifests under `clusters/k3s`. That meant maintaining an OS, Ansible roles,
and k3s upgrades separately.

## Decision

Run the cluster on **Talos Linux**: 3 control-plane VMs and 3 worker VMs on
Proxmox, plus one bare-metal worker (`talos-opti`). Use Talos's built-in VIP
(10.10.10.8) for the API endpoint.

## Alternatives considered

- **Stay on k3s + MicroOS + Ansible**: works, but many moving parts and SSH-managed
  hosts. _(inferred)_
- **Bare metal only**: VMs on Proxmox give snapshots, easy rebuilds and shared
  Ceph storage. The Optiplex is bare metal, probably for direct iGPU access.
  _(inferred: the `opti` schematic includes i915/xe)_
- **Omni-managed Talos**: an Omni stack exists in `stacks/omni` but the cluster is
  driven by talhelper. See [ADR-0003](./0003-talhelper-for-talos-config.md).

## Consequences

- Good: immutable, API-only nodes; upgrades with `task talos:upgrade-node`; Renovate
  bumps Talos and Kubernetes versions in `talos/talenv.yaml`.
- Cost: no SSH for debugging. Use `kubectl debug node/... --profile=sysadmin` (see `NOTES.md`).
- Follow-up: the k3s/Ansible files are still in the repo (`inventory.yml`,
  `playbooks/`, `roles/`, `clusters/`). Archive or delete them.

## References

- `../../talos/talconfig.yaml`, `../../talos/talenv.yaml`, `../../.taskfiles/talos/Taskfile.yaml`
