---
type: Decision
title: One site playbook, and each host gets each role once
description: "ansible/playbooks/site.yml runs every non-k3s playbook in order; no role pulls in a shared role through meta dependencies, and a role listed in several plays is only in plays whose host patterns exclude each other."
tags: [decision, ansible]
status: stable
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T02:13:43Z" }
sources:
  - id: topic
    resource: ../hardware/ansible.md
  - id: site
    resource: ../../ansible/playbooks/site.yml
  - id: vms
    resource: ../../ansible/playbooks/vms.yml
---

# Context and problem

There was no single playbook to converge every host: `proxmox.yml`, `ceph.yml`, `vms.yml` and `komodo.yml` were run
one by one. Hosts also got some roles more than once, in different ways:

- `docker` came from a shared "Komodo common setup" play, and again as a `meta/main.yml` dependency of `komodo` and
  `komodo_periphery`. Ansible only de-duplicates a role within one play, so it ran two or three times per host.
- `docker_data_disk` ran from that play and again from `vms.yml`'s `tag_docker_data` play.
- The shared play also put `docker` on `omv`, whose Docker comes from OMV's compose plugin, against
  `komodo_periphery_install_docker: false` in its host_vars.

`komodo.yml` was one of the service-shaped playbooks that [playbooks by host or host group](2026-12-18-playbooks-per-host-or-host-group.md)
left in place until it was next reworked. The owner asked for one top-level playbook that runs them all, with no role
duplicated, whether through dependencies or by a host being given a role in more than one way.

# Considered options

1. **`site.yml` imports the per-layer playbooks; plays stay by host or host group**, over host patterns that exclude
   each other wherever they share a role; no meta dependencies on shared roles.
2. **One play per role** (by service), each listing the hosts that need it. Duplicates are impossible by construction.
3. **Keep meta dependencies** and rely on Ansible's de-duplication, merging everything into one play so it applies.

# Outcome

Option 1 (agent, from the owner's ask). It keeps [playbooks by host or host group](2026-12-18-playbooks-per-host-or-host-group.md)
and its cluster exception: `proxmox.yml` and `ceph.yml` still run on their own, and `site.yml` only imports them in order.
`komodo.yml` is folded into `vms.yml` as host-group plays (Komodo Core, Komodo agents, OMV), so each host's plays list
everything it runs, Docker included. `omv` gets Periphery and Traefik's files in its own play, after the `omv` role
frees ports 80 and 443. `update_all.yml` stays out of `site.yml`: it reboots hosts, an operation rather than
configuration. The k3s playbooks are left alone.

Option 2 would reverse the host-group decision and lose per-host ordering. Option 3 hides what a host runs inside role
metadata, and a `when` on a dependency (as `komodo_periphery` had) still lets another play apply the role.

# Consequences

- Good: `ansible-playbook ansible/playbooks/site.yml` converges every host; `--limit` narrows it to one.
- Good: a host's roles are all visible in the plays that name it.
- Bad: a role shared by disjoint groups is still listed in each of their plays, and the patterns must keep excluding
  each other (`komodo_agents:!komodo:!omv`) as hosts are added.
- `komodo_periphery_install_docker` is gone: a play either lists `docker`, or the host brings its own Docker, and
  `komodo_periphery` and `traefik` refuse to run without it.

# Confirmation

`ansible-playbook ansible/playbooks/site.yml --list-hosts --list-tasks` shows no role twice for any host. Only
`partition` is used as a `meta/main.yml` dependency, once per disk.
