---
type: Decision
title: A new image never replaces a VM; rebuilds are explicit
description: Terraform ignores changes to a VM's boot image (import_from), so it records what a rebuild starts from; VMs can be release-upgraded in place, and a rebuild is an explicit terraform apply -replace.
tags: [decision, proxmox, terraform, os]
status: stable
x-home-ops-decided: 2026-12-18
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T02:48:51Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T02:50:57Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../hardware/proxmox.md
  - id: module
    resource: ../../modules/proxmox/vm_from_image/main.tf
---

# Context and problem

Every Terraform-built VM boots from a disk imported from a template image (`import_from` in
[`vm_from_image`](../../modules/proxmox/vm_from_image/main.tf)). Changing that image replaced the VM, and replacing a VM
deletes every disk it owns, including Docker data disks (`AGENTS.md`). Moving komodo from Ubuntu 24.04 to 26.04 raised
the question (it turned out not to need the upgrade yet). The owner accepts upgrading VMs in place, as long as that
doesn't conflict with Terraform and the code still says which image the VM is on, so the metadata is right and a rebuild
starts from the current release.

# Considered options

1. Rebuild the VM from the new image, moving its data disk across by hand first.
2. Upgrade in place and leave `import_from` on the old image.
3. Upgrade in place, point `import_from` at the new image, and have Terraform ignore changes to it.

# Outcome

Option 3 (owner). The module ignores `import_from` for every VM, so pointing it at a newer image never replaces one.
The value records which image a rebuild would use, and a VM is rebuilt only on purpose with
`terraform apply -replace=module.<name>.proxmox_virtual_environment_vm.vm`, after its data disk is moved off.
Option 1 costs a disk move and downtime for what a release upgrade does in place. Option 2 leaves the code wrong about
the VM, and a later rebuild would start from the old release.

# Consequences

- Good: bumping a template can no longer delete a VM's disks by accident.
- Good: the code says which release each VM runs; the in-place steps are in [Proxmox](../hardware/proxmox.md).
- Bad: Terraform state keeps the image the VM was first built from; only the code shows the current one.
- Bad: a VM built from an image never matches it exactly after upgrades; a rebuild is the way back to a clean one.

# Confirmation

A `terraform plan` after changing a VM's `import_from` shows no change to that VM.
