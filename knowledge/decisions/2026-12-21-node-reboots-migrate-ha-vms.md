---
type: Decision
title: Proxmox node reboots live-migrate HA VMs
description: "update_all puts each Proxmox node into HA maintenance mode before its reboot and takes it out once Ceph has recovered; the cluster's HA shutdown_policy is migrate (Terraform), so any other reboot moves HA VMs too."
tags: [decision, proxmox, ansible, ha]
status: stable
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T12:58:47Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T13:15:50Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../hardware/ansible.md
  - id: pve-upgrade
    resource: ../../ansible/roles/pve_upgrade
  - id: proxmox-tf
    resource: ../../proxmox.tf
  - id: pve-ha-docs
    resource: https://pve.proxmox.com/pve-docs/chapter-ha-manager.html#ha_manager_node_maintenance
    title: Proxmox VE HA manager, node maintenance and shutdown policy
---

# Context and problem

`update_all.yml` rebooted the Proxmox nodes one at a time and waited for Ceph between them, but did nothing about the
VMs: the reboot was left to the cluster's HA `shutdown_policy`, which was the default, `conditional`. On a reboot
that policy freezes HA resources: their VMs are shut down and start again on the same node once it is back, so every
HA VM was down for the length of the node's reboot and Ceph's recovery. The owner expected them to be live-migrated
(asked 2026-12-21). Their disks are on Ceph RBD, so they can move to any node without copying.

# Considered options

1. **The playbook drives HA maintenance mode** around each reboot: enable it, wait until HA has moved every running HA
   resource off the node, reboot, wait for Ceph, disable it, wait until HA has moved them back.
2. **Set the cluster's `shutdown_policy` to `migrate`** and keep the playbook as it was. The node puts itself in
   maintenance mode when it shuts down, and leaves it as soon as it is back online.
3. **Both.**

# Outcome

Option 3 (the owner, 2026-12-21). The playbook's own maintenance mode is the main mechanism: it gives the play a point
to wait for the migrations before the reboot (so they don't eat into the reboot timeout), and it keeps the VMs away
until Ceph has recovered, where `migrate` alone would bring them back as soon as the node is up. The migrations back
finish before the next node starts, so two drains never overlap. `shutdown_policy=migrate` covers reboots made any
other way (the UI, a shell, a kernel update by hand). It is set through Terraform's `proxmox_cluster_options`, beside
the HA rules, so datacenter options are now in code rather than set in the UI.

If an upgrade fails, the node stays in maintenance mode, so HA keeps its VMs off a node that may be broken; the failure
message says how to take it out.

# Consequences

- HA VMs stay up through `update_all`, apart from a short pause at the end of each live migration.
- VMs that aren't HA resources are still shut down by the reboot.
- A node can't drain while an HA VM has nowhere to go (a strict node-affinity rule whose other nodes are down, or a
  node with too little free memory for it); the play then times out before rebooting, and the node is left in maintenance mode.
- `proxmox_cluster_options` owns the whole `datacenter.cfg`: an option set in the UI shows up in the plan as one to
  remove, until it is added to `proxmox.tf`.

# Confirmation

`ha-manager status` during a run shows the node in maintenance mode and its HA VMs on the other nodes;
`pvesh get /cluster/options` shows `ha: shutdown_policy=migrate`.
