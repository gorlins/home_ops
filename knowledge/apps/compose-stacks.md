---
type: Application
title: Compose stacks
description: Services that run as Docker Compose stacks outside Kubernetes, deployed with Komodo, and why.
tags: [docker, services]
generated: { by: "process:claude-code", at: "2026-12-21T15:25:37Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T13:36:38Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-19T14:09:11Z", x-home-ops-via: pr }
sources:
  - id: stacks
    resource: ../../stacks
---

# Current state

The stacks live in [`stacks/`](../../stacks) and are deployed with **Komodo**, which follows `main` through a GitHub
push webhook, with an hourly run as fallback ([`stacks/komodo.toml`](../../stacks/komodo.toml),
[decision](../decisions/2026-12-21-komodo-gitops-by-webhook.md)). The webhook's listener path is the only part of Komodo
reachable from the internet, through the Compose stacks' tunnel.

| Stack | Why it's outside Kubernetes | Future |
|-------|-----------------------------|--------|
| Omni + Dex | It manages Talos clusters, so it shouldn't run inside one | Depends on the Talos management decision ([Talos cluster](../clusters/talos-cluster.md)) |
| Nextcloud AIO | AIO has features the Helm release doesn't, including its built-in backup | Would consider moving to Kubernetes later |
| Paperless | There's no official Helm chart | Considering moving to Kubernetes |
| Backrest | Backups must keep running when a cluster is down ([decision](../decisions/2026-12-20-backrest-backs-up-the-nas-mounts.md)) | Stays |
| Traefik (each Docker host) | It fronts the host's other stacks; per-host files come from Ansible ([decision](../decisions/2026-12-18-traefik-on-each-docker-host.md); on the komodo host Ansible deploys it, [decision](../decisions/2026-12-19-ansible-deploys-traefik-on-the-komodo-host.md)) | Stays |
| cloudflared | The tunnel for the Docker apps. The Kubernetes cluster has its own tunnel | Would consider merging the two tunnels, but keeping Docker apps independent of Kubernetes is worth something |

Komodo also deploys to the NAS, `omv`, whose Docker comes from OMV's compose plugin. Every other
Docker host (komodo, docker, nextcloud-aio) is to keep Docker's data directory on its own
Ceph RBD disk, a second disk of that VM tagged `docker-data`. Terraform adds it to komodo and docker; nextcloud-aio, built by
hand, gets it by hand. The [`docker_data_disk`](../../ansible/roles/docker_data_disk) role keeps it mounted; moving the
existing data is a manual step (in [`NOTES.md`](../../NOTES.md)). App data that stacks bind-mount stays on CephFS, including the
Nextcloud datadir.

# Decisions

## Keep each Docker host's state on its own disk

- **Decided:** 2026-12-09 · **Confidence:** confirmed

**Why:** Docker volumes live in Docker's data directory on the VM's own disk, which ties them to that VM and its OS.
Nextcloud AIO is the clearest case: its mastercontainer creates all its volumes there, and Komodo Core keeps its Mongo
database there too. With `/var/lib/docker` on a second disk, any Docker host can be rebuilt or moved to another OS
(Fedora CoreOS, see [Proxmox](../hardware/proxmox.md)) and the disk handed to the new VM with `qm disk move`, with nothing copied.

**Alternatives:** Backup and restore at each move (for AIO, its borg backup, which also copies the datadir; slow).
External databases (AIO has no option for one, so it would mean leaving AIO). Volumes on CephFS (a poor fit for
databases such as Postgres and Mongo).

A disk owned by a never-started holder VM, which a rebuilt VM attaches without any move, was rejected as too complex:
moving to a new VM is rare and can be done by hand.

The disk is mounted at Docker's default `/var/lib/docker`, not elsewhere with `data-root` in `daemon.json`. Fedora
CoreOS's SELinux policy already labels `/var/lib/docker`, while another path would need its own labeling rule in Butane.
There is also no Docker config to keep in sync across OSes, and tools that assume the default path keep working. A
missing disk is handled the same either way: Docker waits for the mount (`RequiresMountsFor`). `data-root` would have
made the location explicit and ruled out data hidden under the mount; the role guards against that instead.

**Trade-offs:** The VM owns the disk, so deleting or replacing the VM, including through Terraform, deletes the data
unless the disk is moved off first. The owner accepts this risk, because backups exist; `AGENTS.md` tells agents to stop at
any Terraform plan that would replace such a VM. A disk must never be attached to two running VMs.

## Deploy Docker stacks with Komodo

- **Confidence:** confirmed

**Why:** Not recorded yet.

**Previously:** Portainer stacks. Portainer once ran in the cluster too (`archived/portainer`).

## Keep some services out of Kubernetes

- **Confidence:** confirmed (per-stack reasons above)

**Why:** It avoids circular dependencies, and fits apps that are designed around Docker.

**Trade-offs:** These stacks aren't reconciled by Flux or pinned by Renovate (Nextcloud uses `:latest`).
Which host runs each stack, and how its data is backed up, isn't recorded yet.
