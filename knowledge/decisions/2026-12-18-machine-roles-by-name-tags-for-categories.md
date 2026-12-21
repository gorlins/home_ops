---
type: Decision
title: Machine-specific roles by host name; Proxmox tags for categories
description: A role for one particular VM is assigned by naming the host in the playbook; Proxmox tags only mark broad categories many VMs share (OS, cephfs-client, docker-data).
tags: [decision, ansible, proxmox, inventory]
status: stable
x-home-ops-decided: 2026-12-18
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-18T03:38:22Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-18T03:48:12Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../hardware/ansible.md
  - id: vms
    resource: ../../ansible/playbooks/hosts.yml
---

# Context and problem

Since 2026-12-04, Proxmox tags have been the contract between Terraform and Ansible: each tag becomes a group
`tag_<tag>`, and playbooks target those groups ([Ansible](../hardware/ansible.md)). The first draft of the OMV
certificate role followed that and asked for an `openmediavault` tag on one VM. In review of PR 377 the owner said tags
make sense for broad categories, such as the OS, but not for roles that belong to one machine.

# Considered options

1. Tags for everything, as before: a new tag per machine-specific role.
2. Tags for broad categories only; a role for one machine names the host in the playbook.

# Outcome

Option 2 (owner). Tags stay for categories many VMs share and that Terraform sets alongside the VM (OS, `cephfs-client`,
`docker-data`). A role that exists for one machine (OMV on `omv`, Nextcloud AIO on `nextcloud-aio`, Komodo Core on
`komodo`) is assigned by naming that host in the playbook, where a reader sees it without looking in Proxmox.

# Consequences

- Good: what runs on a machine is visible in the playbook, not split between git and a tag set in the Proxmox UI.
- Good: no tag to add by hand on VMs Terraform doesn't build yet.
- Bad: renaming or replacing a machine means editing the playbook as well as Terraform.
- Existing tag groups (`tag_komodo_agent`, `tag_cephfs_client`, `tag_docker_data`) stay; move one to host names only if
  it turns out to mean one machine.

# Confirmation

Playbooks target `tag_*` groups only for categories; each machine-specific play names its hosts.
