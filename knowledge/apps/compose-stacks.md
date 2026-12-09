---
type: Application
title: Compose stacks
description: Services that run as Docker Compose stacks outside Kubernetes (Omni + Dex, Nextcloud AIO, Paperless, cloudflared), deployed with Komodo, and why.
tags: [docker, services]
generated: { by: "process:claude-code", at: "2026-12-09T03:40:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:22:35Z" }
sources:
  - id: stacks
    resource: ../../stacks
---

# Current state

The stacks live in [`stacks/`](../../stacks) and are deployed with **Komodo**.

| Stack | Why it's outside Kubernetes | Future |
|-------|-----------------------------|--------|
| Omni + Dex | It manages Talos clusters, so it shouldn't run inside one | Depends on the Talos management decision ([Talos cluster](../clusters/talos-cluster.md)) |
| Nextcloud AIO | AIO has features the Helm release doesn't, including its built-in backup | Would consider moving to Kubernetes later |
| Paperless | There's no official Helm chart | Considering moving to Kubernetes |
| cloudflared | The tunnel for the Docker apps. The Kubernetes cluster has its own tunnel | Would consider merging the two tunnels, but keeping Docker apps independent of Kubernetes is worth something |

Every Docker host (the Komodo hosts: komodo, docker, nextcloud-aio) is to keep Docker's data directory on its own
Ceph RBD disk, owned by a holder VM ([`modules/proxmox/disk_holder`](../../modules/proxmox/disk_holder), steps in
[`NOTES.md`](../../NOTES.md)). nextcloud-aio is first. App data that stacks bind-mount stays on CephFS, including the
Nextcloud datadir.

# Decisions

## Keep each Docker host's state on a disk the VM doesn't own

- **Decided:** 2026-12-09 · **Confidence:** confirmed

**Why:** Docker volumes live in Docker's data directory on the VM's own disk, which ties them to that VM and its OS.
Nextcloud AIO is the clearest case: its mastercontainer creates all its volumes there, and Komodo Core keeps its Mongo
database there too. With `/var/lib/docker` on a disk owned by a never-started holder VM, any Docker host can be rebuilt
or moved to another OS (Fedora CoreOS, see [Proxmox](../hardware/proxmox.md)) and the disk reattached, with nothing copied.

**Alternatives:** Backup and restore at each move (for AIO, its borg backup, which also copies the datadir; slow).
External databases (AIO has no option for one, so it would mean leaving AIO). Volumes on CephFS (a poor fit for
databases such as Postgres and Mongo).

**Trade-offs:** bpg/proxmox calls attaching another VM's disks experimental. A disk must never be attached to two
running VMs.

## Deploy Docker stacks with Komodo

- **Confidence:** confirmed

**Why:** Not recorded yet.

**Previously:** Portainer stacks. Portainer once ran in the cluster too (`archived/portainer`).

## Keep some services out of Kubernetes

- **Confidence:** confirmed (per-stack reasons above)

**Why:** It avoids circular dependencies, and fits apps that are designed around Docker.

**Trade-offs:** These stacks aren't reconciled by Flux or pinned by Renovate (Nextcloud uses `:latest`).
Which host runs each stack, and how its data is backed up, isn't recorded yet.
