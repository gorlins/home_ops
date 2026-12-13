---
type: Decision
title: "Proposed: Talos clusters managed by Omni from a small management cluster"
description: "Draft, not decided: a single-node Talos management cluster in a Proxmox HA VM runs Omni; Omni manages a Talos prod cluster and an on-demand Talos dev cluster; the k3s cluster is retired."
tags: [decision, kubernetes, talos, k3s, omni, hardware]
status: draft
x-home-ops-decided: 2026-12-13
x-home-ops-confidence: inferred
generated: { by: "process:claude-code", at: "2026-12-13T23:12:12Z" }
sources:
  - id: talos-topic
    resource: ../clusters/talos-cluster.md
  - id: k3s-topic
    resource: ../clusters/k3s-cluster.md
  - id: nodes
    resource: ../hardware/nodes.md
  - id: proxmox
    resource: ../hardware/proxmox.md
  - id: omni-stack
    resource: ../../stacks/omni
  - id: talhelper-archived
    resource: https://github.com/budimanjojo/talhelper
    title: talhelper README (archived 2026-08-26, points to topf and talstomize)
  - id: talstomize
    resource: https://github.com/mirceanton/talstomize
  - id: topf
    resource: https://github.com/postfinance/topf
  - id: talos-releases
    resource: https://github.com/siderolabs/talos/releases
  - id: omni-licensing
    resource: https://docs.siderolabs.com/omni/self-hosted/production-vs-non-production
  - id: omni-pricing
    resource: https://www.siderolabs.com/pricing
  - id: omni-import
    resource: https://docs.siderolabs.com/omni/cluster-management/importing-talos-clusters
  - id: omni-templates
    resource: https://docs.siderolabs.com/omni/reference/cluster-templates
  - id: capi-talos
    resource: https://siderolabs.com/blog/talos-linux-capi-community-maintenance/
    title: The Talos Linux Cluster API providers are moving to community maintenance
---

> **Draft.** This record proposes a direction for the owner to accept, change or reject. Nothing in it is decided
> yet. The questions it still needs answered are at the end. When the owner decides, fill in the outcome and set
> `status` (see [Recording decisions](../okf/decision-records.md)).

# Context and problem

Two Kubernetes clusters run today ([Nodes](../hardware/nodes.md)):

- **Talos** (`kubernetes`): 3 control-plane VMs and 3 worker VMs on Proxmox, plus `talos-opti`, a bare-metal Dell
  Optiplex worker. It runs every app (Authentik, Gitea, Immich, observability, the Ceph CSI for Proxmox's Ceph, and the
  SMB gateway in progress). Talos v1.13.13, Kubernetes v1.36.7, configured with **talhelper**.
- **k3s** on openSUSE MicroOS: 3 VMs (`uk3s-1..3`) plus the Intel **Mac mini** (2018, T2, Apple NVMe), all servers,
  installed by Ansible, reconciled from `clusters/k3s`. It runs only shared infrastructure (Cilium, cert-manager, Dex,
  kured, Longhorn, kube-prometheus-stack); its purpose was never recorded.

What forces a choice now:

1. **talhelper is gone.** Its repository was archived on 2026-08-26 and its README calls it abandoned, pointing to
   [topf](https://github.com/postfinance/topf) and [talstomize](https://github.com/mirceanton/talstomize). Whatever
   generates and applies the Talos config has to change, and that choice was parked as "Omni, Terraform, or drop Talos
   for k3s" ([Talos cluster](../clusters/talos-cluster.md)).
2. **Two peer clusters mean two of everything**: two OS toolchains, two Flux trees (`kubernetes/` and `clusters/`), two
   ingress stacks and two monitoring stacks. The owner does not want two main clusters (2026-12-13), but is open to a
   **management cluster** for Omni (or Rancher) and anything else critical, plus the main cluster, plus a **dev
   cluster** for CI/CD validation. Talos everywhere is preferred unless something else has a real benefit, such as a
   small k3s management cluster. **Nothing may hang on one piece of hardware**: a single-node cluster on bare metal is
   out; a single-node cluster in a Proxmox HA VM, or three nodes of which one is bare metal, is fine.
3. **Kernel versions now matter for Ceph.** Kernel RBD and CephFS clients need Linux 7.0+ to use the aes256k cephx keys
   the Proxmox Ceph cluster is moving to. Talos 1.13 and 1.14 ship Linux 6.18, so the Ceph CSI *node* keys can't be
   rotated yet. Talos 1.15 (rc.0 on 2026-12-09) ships Linux 7.3.8. Fedora CoreOS and MicroOS already ship 7.3; Flatcar
   still ships 6.18 in every channel.
4. **Hardware:** the Mac mini can't run Talos today (it runs MicroOS for k3s), a Raspberry Pi 4 is spare, and the
   Optiplex could go back to being a Proxmox/Ceph node, as it was under the hostname `pve-opti`, and host a VM. Ceph is
   nearly full (osd.8, 12 and 15 nearfull), so more OSD capacity is worth something on its own. Home Assistant runs as
   a Proxmox VM, not yet in Terraform.

# Decision drivers

From the owner's stated preferences (see also [Proxmox](../hardware/proxmox.md) and [Compose stacks](../apps/compose-stacks.md)):

- **Declarative, no host-local state.** Everything about a node comes from git; secrets from SOPS or Parameter Store.
- **Few moving parts and few external dependencies.** The owner is moving off HCP Terraform for that reason, and keeps
  the Proxmox UI independent of Kubernetes. Whatever manages the clusters must not depend on the clusters it manages.
- **Interchangeable Kubernetes nodes** (cattle), rebuilt rather than changed in place; stateful pets go on Ubuntu + Ansible.
- **Kernel 7.0+ on any node that mounts Ceph** with the kernel client.
- **Upgrades driven by Renovate**, one node at a time.
- **No single hardware failure takes out a function**, management included (owner, 2026-12-13).
- **A dev cluster for CI/CD validation** should be cheap to create, reset and throw away.
- One person runs all of this in spare time, so every extra toolchain costs.

# Considered options

**Workload clusters (prod and dev)**

1. **Talos** for both.
2. **k3s** on an immutable OS (Fedora CoreOS, MicroOS; Flatcar is out for its 6.18 kernel). Every Talos app would move.

**What manages the Talos clusters**

- a. **Omni, self-hosted**, on a small management cluster. Declarative cluster templates (`omnictl cluster template
  sync`), rolling upgrades, a UI, and a Proxmox infrastructure provider that creates the VMs from machine classes.
  It can import an existing Talos cluster without rebuilding it (experimental since Omni 1.3). Free for personal
  home-lab use under the BSL.
- b. **Omni, self-hosted, as a Docker stack** on a pet VM (`stacks/omni` today), with no management cluster.
- c. **Omni SaaS Hobby**: $10/month, up to 10 nodes, one user.
- d. **Cluster API** on a management cluster: CAPMOX for Proxmox VMs, plus Sidero's Talos bootstrap and control-plane
  providers, all reconciled by Flux.
- e. **Rancher** on a management cluster.
- f. **No management plane**: talstomize (or topf, or Terraform's `siderolabs/talos` provider) + `talosctl` from a
  workstation, per cluster.

**What the management cluster runs on** (options a, d, e)

Omni can't manage the cluster it runs on, so the management cluster needs its own toolchain whichever is picked.

- i. **One Talos VM under Proxmox HA**, its disk on Ceph RBD so HA can restart it on any node; configured with talstomize.
- ii. **Three Talos VMs** on different Proxmox nodes, configured with talstomize.
- iii. **Three-node k3s**: the Mac mini plus two MicroOS VMs (today's k3s cluster, shrunk), with the existing Ansible roles.
- iv. **k3s on the Mac mini alone**: ruled out by the owner (a single bare-metal node is a single point of failure).

# Proposed outcome

**Workload clusters on Talos (1), managed by self-hosted Omni (a), which runs on a single-node Talos management cluster in
a Proxmox HA VM (i).** This is the agent's recommendation, not a decision.

## Three clusters, each with one job

| Cluster | Runs | Nodes | Managed by |
|---|---|---|---|
| `mgmt` | Omni, its Dex, Flux; only what is needed to repair the other clusters | One Talos VM, Proxmox HA, disk on Ceph | talstomize + Flux |
| `prod` (today's `kubernetes`) | Every app | 3 control planes + workers, Talos VMs on Proxmox | Omni (imported, not rebuilt) |
| `dev` | CI/CD validation of `clusters/` changes, Renovate PRs, Talos upgrades | 1–3 small Talos VMs, created and destroyed on demand | Omni + Proxmox infrastructure provider |

## Why Talos for the workload clusters

- Every app already runs on Talos. Moving to k3s means moving Authentik, Gitea, Immich, CloudNativePG, Ceph CSI and the
  rest, for a platform that is no more declarative: k3s nodes still need an OS toolchain (Butane or Ansible) and a host
  to patch, where Talos has neither.
- The kernel gap closes with Talos 1.15, which Renovate will bring in once it is released.
- The Secure Boot + TPM path (and disk encryption later) only exists on Talos.

## Why Omni, now that there are several clusters

An earlier version of this draft recommended talstomize and no Omni, because Omni's strengths pay off with several
clusters. With a dev cluster, there are several:

- **Dev clusters become cheap.** A cluster template plus a Proxmox machine class lets a dev cluster be created from git,
  tested against and torn down, without Terraform VMs or hand-run `talosctl`. That is the CI/CD validation use case.
- **One tool for every Talos cluster**: config patches, upgrades (Talos and Kubernetes), node replacement, and a UI,
  instead of a generator plus Taskfile per cluster.
- **Cluster templates live in git** and are applied with `omnictl cluster template sync`, which a CI job can run.
- **No rebuild to adopt it**: Omni can import the running cluster, keeping its config as patches.
- It is Sidero's supported path. The alternatives are weaker: Sidero has moved its Cluster API Talos providers to
  community maintenance and points users to Omni (option d), and Rancher only imports Talos clusters as generic ones,
  adding a heavy UI and Fleet, which overlaps Flux, without managing the nodes (option e).

Costs accepted with it:

- **Omni is a stateful service the clusters depend on for management** (not for running: workloads keep running if Omni
  is down). Its etcd is backed up to S3 (Ceph RGW, or B2) and its private key and secrets come from SOPS, so it can be
  rebuilt from git.
- **Licensing:** the BSL allows personal home-lab use for free, but Sidero's guidance counts hosting or supporting any
  environment your own operations depend on as production use. A home lab the household relies on sits in a grey zone.
  Omni SaaS Hobby (option c) at $10/month removes the question but adds an internet dependency, against the move off HCP.
- **Omni's login must not depend on the clusters it manages**: it gets its own Dex on `mgmt` (as `stacks/omni` has),
  not Authentik on `prod`.

## Why the management cluster is one Talos VM under Proxmox HA

- **No single hardware failure takes it down for long.** With its disk on Ceph RBD, Proxmox HA restarts the VM on another
  node within a few minutes of its host failing. Management tolerates minutes of downtime: workloads keep running
  while Omni is away.
- **Talos everywhere.** The same OS, image factory and upgrade path as `prod` and `dev`. The only extra is talstomize
  (or `talosctl` with patch files) for this one node, because Omni can't manage its own cluster.
- **Smallest thing that works.** One VM, no etcd quorum to keep, and a Flux tree like any other cluster.
- It is **not** independent of Proxmox and Ceph: if the whole Proxmox cluster is down, so is Omni. But then every
  workload is down too, and the thing to repair is Proxmox, which doesn't need Omni. Its etcd backup goes to S3 off
  Ceph as well (B2), so Omni can be rebuilt even if Ceph is lost.
- Kept small on purpose: Omni, Dex, Flux, cert-manager, and maybe uptime checks (Gatus) for the other clusters. Nothing
  else goes there.

The alternatives:

- **ii, three Talos VMs**: survives a node loss with no restart, but triples the resources and adds etcd quorum for a
  service that tolerates a few minutes' outage.
- **iii, three-node k3s with the Mac mini**: uses the Mac mini, but brings back a second OS and toolchain (MicroOS,
  Ansible, k3s) for one small cluster. Its two VMs live on Proxmox, so it is no more independent of Proxmox than option i:
  with Proxmox down, the Mac mini alone has no quorum.

Option b (Omni as a Docker stack on a pet VM) is the fallback if a management cluster is more than wanted: same Omni,
but configured by Ansible + Komodo instead of Flux, and on Proxmox. Option f stays the fallback if Omni is dropped: Omni
keeps each cluster's config as Talos patches, so moving to talstomize later costs little.

## Hardware plan

| Machine | Today | Proposed | Why |
|---|---|---|---|
| `pve-1..3` | Proxmox + Ceph | Unchanged | Host the `prod` and `dev` Talos VMs. |
| Dell Optiplex | Bare-metal Talos worker `talos-opti`, with an Intel iGPU and a dual Coral Edge TPU PCIe card; nothing critical uses either | **Back to Proxmox + Ceph as `pve-opti`**, with its disks as OSDs, hosting a `prod` worker VM that gets the iGPU and the Coral card by PCI passthrough, tainted for Frigate | More OSD capacity while Ceph is nearfull. Frigate (planned, in Kubernetes) uses the iGPU for video decoding and the Coral, or OpenVINO on the iGPU, for detection. That VM can't move to another host (passthrough), which is inherent to Frigate needing this hardware: the rest of `prod` doesn't depend on it. Its Talos schematic adds `i915` and the `gasket-driver` extension (checked 2026-12-13: Sidero builds Google's archived gasket driver with its own patches for Linux 6.12, 6.13+ and 7.1+, so it builds for Talos 1.15's 7.3 kernel, signed like the rest of Talos; on Ubuntu it would be an unmaintained DKMS package or a community fork). |
| Mac mini (2018, T2) | k3s server on MicroOS | **Proxmox compute node** without OSDs, if Proxmox runs on it | Runs `prod` or `dev` Talos VMs. Its only disk is the internal Apple SSD, so no OSD. If Proxmox won't run on it, it has no role in this plan. |
| Raspberry Pi 4 | Spare | **Proxmox QDevice** (corosync quorum vote), only if the Proxmox node count is even | With the Optiplex back, Proxmox has four nodes, which split 2–2 and lose quorum; a QDevice is the fifth vote. With the Mac mini as a fifth node it isn't needed. Not a Kubernetes node: one arm64 node adds multi-arch images and little capacity. |
| `vault` (Protectli) | Proxmox Backup Server | Unchanged | |
| Home Assistant | VM on Proxmox, not yet in Terraform | Unchanged; stays a VM outside Kubernetes | Importing it into Terraform, and what (if anything) Ansible should manage, is separate work. |

# Consequences

- Good: one workload platform (Talos), and each cluster has one stated job.
- Good: dev clusters on demand for CI/CD, and Talos/Kubernetes upgrades rehearsed on `dev` before `prod`.
- Good: aes256k for every Ceph client once Talos 1.15 is in, so `--restrict-ciphers` becomes possible after the Docker
  hosts move too.
- Good: more Ceph capacity from the Optiplex's disks; the Pi gets a job.
- Good: the k3s cluster, its MicroOS template and Ansible k3s roles retire; every Kubernetes node runs Talos.
- Bad: `mgmt` is outside Omni, so one Talos node is still configured with talstomize.
- Bad: `mgmt` depends on Proxmox and Ceph like everything else.
- Bad: Omni is new, stateful, BSL-licensed, and makes Sidero Labs a bigger dependency (OS, kernel schedule, management).
- Bad: Talos config changes become Omni patches synced from git, not files applied by hand; the repo's `talos/` layout
  changes to cluster templates.
- Bad: re-installing the Optiplex as Proxmox means draining `talos-opti` and rebalancing Ceph.

# Questions for the owner

1. Does Proxmox run on the Mac mini? That decides whether it becomes a fifth Proxmox node. (Talos on it: the owner tried
   and it didn't boot, matching reports online, 2026-12-13. The plan doesn't need it, since Talos runs in VMs.)
2. (Answered 2026-12-13: nothing critical uses the iGPU now; Frigate is planned, ideally in Kubernetes, and the Optiplex
   also holds a dual Coral TPU card.)
3. Is the Omni licensing grey zone acceptable, or is Omni SaaS Hobby preferable?
4. What else counts as "critical" for `mgmt`? The proposal keeps it to Omni and what Omni needs.
5. For Frigate: keep the Coral, or detect with OpenVINO on the iGPU (no Coral driver to carry)? Does the Optiplex's PCIe slot
   see both Edge TPUs on the dual card? Many slots only expose one.
6. How much data disk does the Optiplex have, and is it SSD? That decides whether it is worth an OSD.
