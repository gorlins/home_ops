---
type: Decision
title: Playbooks are organised by host or host group, not by service
description: "A play names a host or host group and lists every role it needs (e.g. omv runs cephfs_client, omv and traefik in one play); a service shared by several hosts is a role added to each host's play. Exception, clusters: one playbook per cluster layer (Proxmox, Ceph, k3s), managed one at a time."
tags: [decision, ansible]
status: stable
x-home-ops-decided: 2026-12-18
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-18T22:14:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-18T22:22:25Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../hardware/ansible.md
  - id: vms
    resource: ../../ansible/playbooks/hosts.yml
---

# Context and problem

The first draft of Traefik on the Docker hosts (PR 381) added a `traefik.yml` playbook that applied the `traefik` role to
every host that runs Traefik. The owner, reviewing it, said playbooks are meant to be collated by host or host group,
because roles usually need combining per type of host.

# Considered options

1. **By host or host group:** each play names its hosts and lists all of their roles.
2. **By service:** one playbook per role or service, each listing the hosts it applies to.
3. **By host, except clusters** (the owner's refinement in the same review).

# Outcome

Option 3 (the owner). Running a host's play configures everything it needs, in an order chosen for that host (on
`omv`, the `omv` role frees ports 80 and 443 before Traefik is deployed). A service several hosts share is a role added
to each of their plays.

**Exception, clusters:** a cluster spread over hosts gets its own playbook per layer, so each cluster is managed on its
own: `proxmox.yml` and `ceph.yml` run on the same nodes and could be one play, but stay apart; the k3s playbooks
manage the cluster separately from any play that configures its hosts' OS. Existing service-shaped playbooks (`komodo.yml`, `update_all.yml`) stay until they are next
reworked; `update_all.yml` is an operation across hosts rather than configuration, so it fits neither pattern.

# Consequences

- Good: one place shows everything a host runs, alongside
  [roles named by host](2026-12-18-machine-roles-by-name-tags-for-categories.md).
- Bad: a role shared by many hosts is listed in many plays.
