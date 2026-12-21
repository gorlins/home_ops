---
type: Decision
title: One site playbook, and each host gets each role once
description: "ansible/playbooks/site.yml runs every non-k3s playbook in order; no role pulls in a shared role through meta dependencies, and plays name their hosts explicitly, without exclusions, so a role listed in several plays is only in plays whose hosts do not overlap."
tags: [decision, ansible]
status: stable
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T11:49:34Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T11:55:47Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../hardware/ansible.md
  - id: site
    resource: ../../ansible/playbooks/site.yml
  - id: komodo
    resource: ../../ansible/playbooks/komodo.yml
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

1. **`site.yml` imports the per-layer playbooks; plays stay by host or host group**, each naming its hosts explicitly
   (a host, a static group or a tag group), with no host in two plays that share a role; no meta dependencies on shared
   roles. Komodo keeps its own playbook.
2. **One play per role** (by service), each listing the hosts that need it. Duplicates are impossible by construction.
3. **Keep meta dependencies** and rely on Ansible's de-duplication, merging everything into one play so it applies.
4. **As option 1, with `komodo.yml` folded into `vms.yml`** as host-group plays.
5. **As option 1, keeping plays apart with exclusions** such as `komodo_agents:!komodo:!omv`.

# Outcome

Option 1 (the owner, in review of PR 409). It keeps [playbooks by host or host group](2026-12-18-playbooks-per-host-or-host-group.md)
and its cluster exception: `proxmox.yml` and `ceph.yml` still run on their own, and `site.yml` only imports them in order,
then `hosts.yml`, then `komodo.yml`. `vms.yml` is renamed `hosts.yml` (the owner, in review): it holds hosts that aren't
part of a cluster or layer. Komodo spans its VMs much like a cluster, so it stays one playbook managed as a
layer, the way the cluster exception treats Proxmox and Ceph, in two plays: Core on `komodo`, and every agent in
`komodo_agents`, `omv` included. The `docker` role makes sure Docker is there on every Docker host; on `omv`, where
OMV's compose plugin installs Docker, `docker_install: false` makes it check for Docker instead of installing it. `hosts.yml`
runs first so that on `omv` the `omv` role frees ports 80 and 443 before Traefik takes them. `update_all.yml` stays out
of `site.yml`: it reboots hosts, an operation rather than configuration. The k3s playbooks are left alone.

Option 5, in the second draft, kept plays apart with exclusions (and a third draft gave `omv` a Komodo play of its own
to avoid them); the owner found both messy and fragile, since a pattern written for one host goes on matching whatever
joins a group later. Option 4, the first draft of PR 409, made each host's plays complete in one file, but the owner found Komodo useful as
a playbook of its own. Option 2 would reverse the host-group decision and lose per-host ordering. Option 3 hides what a
host runs inside role metadata, and a `when` on a dependency (as `komodo_periphery` had) still lets another play apply
the role.

# Consequences

- Good: `ansible-playbook ansible/playbooks/site.yml` converges every host; `--limit` narrows it to one.
- Good: a host's roles are all visible in the plays that name it, in `hosts.yml` and `komodo.yml`.
- Bad: a role shared by disjoint groups is still listed in each of their plays.
- Bad: nothing enforces the disjointness. `komodo` must not join `komodo_agents` (Core runs its own Periphery).
- `komodo_periphery_install_docker` becomes the `docker` role's own `docker_install`. On `omv` the role now also applies
  its shared settings (the `docker` group and the daily `docker system prune --volumes` cron job).

# Confirmation

`ansible-playbook ansible/playbooks/site.yml --list-hosts --list-tasks` shows no role twice for any host. Only
`partition` is used as a `meta/main.yml` dependency, once per disk.
