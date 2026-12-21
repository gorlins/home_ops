---
type: Decision
title: "Proposed: Talos clusters managed by Omni from a small management cluster"
description: "Draft, not decided: a single-node Talos management cluster in a Proxmox HA VM runs Omni; Omni manages a Talos prod cluster and an on-demand Talos dev cluster; the k3s cluster is retired."
tags: [decision, kubernetes, talos, k3s, omni, hardware]
status: draft
x-home-ops-decided: 2026-12-13
x-home-ops-confidence: inferred
generated: { by: "process:claude-code", at: "2026-12-14T00:12:48Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T03:34:08Z", x-home-ops-via: pr }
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
- **k3s** on openSUSE MicroOS: 3 VMs (`uk3s-1..3`), the Intel **Mac mini** (2018, T2, Apple NVMe) and an **Optiplex 7050 Micro** (not in the Ansible inventory),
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
| `mgmt` | Omni, its Dex, Omni's Proxmox infrastructure provider, Flux; only what is needed to repair the other clusters | One Talos VM, Proxmox HA, disk on Ceph | talstomize + Flux |
| `prod` (replaces today's `kubernetes`) | Every app | 3 control planes + workers, Talos VMs on Proxmox | Omni + Proxmox infrastructure provider, built fresh from a cluster template |
| `dev` | CI/CD validation of `clusters/` changes, Renovate PRs, Talos upgrades | 1–3 small Talos VMs, created and destroyed on demand | Omni + Proxmox infrastructure provider |

Each Proxmox node's NVMe holds the VMs tied to that node and works well passed through to a Talos worker for Longhorn or
local-path volumes ([Nodes](../hardware/nodes.md)). That pattern carries over: a `prod` machine class per node can pass
its NVMe through, which pins that worker to its node, as today. Control planes and `mgmt` stay movable.

**Omni's Proxmox infrastructure provider** is a separate container that talks to Omni's API (with an infrastructure
provider key) and to the Proxmox API (with its own API token, limited to VMs), and creates or deletes VMs to match the
machine classes Omni asks for. Sidero documents running it with Docker; it needs no host access, so here it runs as a
Deployment on `mgmt` next to Omni, reconciled by Flux, with its key and token from SOPS. Machine classes set the Proxmox
storage, extra disks, Proxmox HA, and PCI passthrough through Proxmox resource mappings (used for the Frigate worker below).
`mgmt`'s own VM is the one VM Omni doesn't create: Terraform builds it, as it builds the Talos VMs today.

## Node layout: control planes and workers

**`prod` keeps control planes and workers on separate VMs**, as today: 3 small control-plane VMs that run no workloads,
plus workers. Running workloads on the control planes (Talos `allowSchedulingOnControlPlanes`) would save the control
planes' few GB each, but a misbehaving pod could then starve etcd and the API server, and a control-plane VM could no
longer be moved freely. With about 300 GB of RAM across the Proxmox nodes, separation is affordable. `mgmt` and `dev` are
small and disposable, so each runs as combined nodes (control plane that also schedules workloads).

The two kinds of VM are placed differently:

- **Movable**: the control planes and `mgmt`. Small disks on Ceph RBD, under Proxmox HA, so a host failure restarts them
  elsewhere. Proxmox HA affinity rules keep the three `prod` control planes on different hosts, so etcd keeps quorum
  when one host fails.
- **Pinned**: workers that use a host's own hardware (its NVMe for Longhorn and local-path, or the 7040's iGPU and Coral).
  They can't move; losing one host loses that worker, and Kubernetes reschedules its pods on the others.

| Machine | Runs (in `prod` unless noted) |
|---|---|
| `pve-1` (R720, 64 GB) | One control plane (movable) + one worker with its NVMe (pinned) |
| `pve-2` (R630, 64 GB) | One control plane (movable) + one worker with its NVMe (pinned) |
| `pve-3` (R630, 128 GB) | One control plane (movable) + one worker with its NVMe (pinned); preferred host for `mgmt` (movable) and for `dev` VMs (created on demand) |
| Optiplex 7040 (40 GB) | One worker only, with the iGPU and Coral (pinned), tainted for Frigate. No control plane: three control planes, one per server, is enough for quorum, and keeping them off the desktop machines keeps etcd on the hosts with the most headroom |
| Optiplex 7050 Micro (8 GB) | Bare-metal worker only |
| Mac mini (32 GB), if it runs Proxmox | One extra worker (pinned to its SSD), or room for `dev` |

## Why Talos for the workload clusters

Judged on the end state, not on what migrating would cost (the owner, 2026-12-13: migration is not a concern):

- **One declarative layer instead of two.** A Talos node is its machine config: no OS underneath to configure, patch or
  drift. k3s needs an OS plus k3s on top: on Fedora CoreOS, Butane/Ignition that applies only on first boot (so every
  node change is a rebuild, which `butane/README.md` found heavy for the Docker hosts) plus Zincati and the
  system-upgrade-controller for two separate update streams; on MicroOS, Ansible run against a live host, which can drift.
- **Smaller attack surface**: no shell, SSH or package manager; everything goes through an authenticated API.
- **Secure Boot, TPM-sealed disk encryption and signed kernel modules** are built in (the VM nodes already use Secure
  Boot). Drivers come as signed extensions built for each release, such as `i915` and the Coral `gasket-driver`.
- **A management plane exists for it**: Omni creates, upgrades and tears down Talos clusters on Proxmox from templates,
  which is what makes on-demand dev clusters cheap. The k3s equivalents are Rancher, or Cluster API with community k3s
  providers, both heavier.
- What k3s on a general-purpose OS would give: choosing the kernel independently of Sidero (the aes256k gap closes with
  Talos 1.15's Linux 7.3 anyway), a shell for debugging (Talos has `kubectl debug node/... --profile=sysadmin`), and
  running on hardware Talos can't boot, such as the Mac mini (irrelevant when every node is a VM).

## Why Omni, now that there are several clusters

An earlier version of this draft recommended talstomize and no Omni, because Omni's strengths pay off with several
clusters. With a dev cluster, there are several:

- **Dev clusters become cheap.** A cluster template plus a Proxmox machine class lets a dev cluster be created from git,
  tested against and torn down, without Terraform VMs or hand-run `talosctl`. That is the CI/CD validation use case.
- **One tool for every Talos cluster**: config patches, upgrades (Talos and Kubernetes), node replacement, and a UI,
  instead of a generator plus Taskfile per cluster.
- **Cluster templates live in git** and are applied with `omnictl cluster template sync`, which a CI job can run.
- **`prod` is built fresh** from a template rather than imported: Omni can import a running Talos cluster, but the
  feature is experimental, and a fresh build gives a cluster whose whole definition is in git from day one. Apps move
  over with Flux; data moves by restoring backups or with `korb`/volume snapshots, per app.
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

What each physical machine would run directly. Which machines exist, their specs and what they run today are in
[Nodes](../hardware/nodes.md); this lists only the proposed changes and why.

- **`pve-1..3`, `vault`**: unchanged.
- **Optiplex 7040 → Proxmox VE + Ceph** (`pve-opti` again), so its disks can join Ceph and its iGPU and Coral can go to a VM. With 1 TB SSDs in its two
  free SATA bays it is a small Ceph node laid out like the others. Its iGPU and Coral card go to one `prod` worker VM for
  Frigate (planned) through an Omni machine class; that VM can't move hosts, which is inherent to Frigate needing this
  hardware, and nothing else in `prod` depends on it. Talos builds the needed `i915` and `gasket-driver` extensions for
  current kernels (checked 2026-12-13: Sidero patches Google's archived gasket driver for Linux 6.12, 6.13+ and 7.1+;
  on Ubuntu it would be an unmaintained DKMS package or a community fork).
- **Optiplex 7050 Micro → bare-metal Talos worker in `prod`**, registered with Omni like the VMs. With 8 GB (2 SO-DIMM
  slots, 32 GB max) it can't usefully host Proxmox plus a Talos VM: Proxmox and its Ceph client take a few GB, leaving one
  small VM for the price of a hypervisor. As a bare-metal worker all 8 GB go to pods, its HD 630 iGPU is available for
  Quick Sync transcoding, and losing it only reschedules pods. Proxmox VE becomes worth it only with a RAM upgrade to
  32 GB, and even then it would host one or two workers that can't move (local disk), so bare metal stays simpler.
- **Mac mini → Proxmox VE, compute only**, if Proxmox runs on it; otherwise no role. Talos didn't boot on it (owner,
  2026-12-13), and its only disk is the internal SSD, so no OSD.
- **Raspberry Pi 4 → corosync QDevice** if Proxmox ends up with an even number of nodes. `pve-1..3` plus the 7040 is
  four, so the Pi is the fifth vote; with the Mac mini as a fifth node it isn't needed.

So every physical machine but the backup server, the 7050 Micro and possibly the Pi runs Proxmox VE. Every Kubernetes
node runs Talos: VMs on Proxmox, plus the 7050 Micro on bare metal as a worker (never a single-node cluster).

# Consequences

- Good: one workload platform (Talos), and each cluster has one stated job.
- Good: dev clusters on demand for CI/CD, and Talos/Kubernetes upgrades rehearsed on `dev` before `prod`.
- Good: aes256k for every Ceph client once Talos 1.15 is in, so `--restrict-ciphers` becomes possible after the Docker
  hosts move too.
- Good: every machine but the backup server runs one platform, Proxmox; the Pi gets a job if the node count is even.
- Good: the k3s cluster, its MicroOS template and Ansible k3s roles retire; every Kubernetes node runs Talos.
- Bad: `mgmt` is outside Omni, so one Talos node is still configured with talstomize.
- Bad: `mgmt` depends on Proxmox and Ceph like everything else.
- Bad: Omni is new, stateful, BSL-licensed, and makes Sidero Labs a bigger dependency (OS, kernel schedule, management).
- Bad: Talos config changes become Omni patches synced from git, not files applied by hand; the repo's `talos/` layout
  changes to cluster templates.
- Bad: re-installing the Optiplex as Proxmox means draining `talos-opti` and rebalancing Ceph.

# Questions for the owner

1. Does Proxmox run on the Mac mini? That decides whether it becomes a fifth Proxmox node. (Talos on it: the owner tried
   and it didn't boot, matching reports online, 2026-12-13. The plan doesn't need it, since Talos runs in VMs.) The Mac mini
   (6 cores, 32 GB) has room for Proxmox plus a Talos worker VM.
2. Is the Omni licensing grey zone acceptable, or is Omni SaaS Hobby preferable?
3. What else counts as "critical" for `mgmt`? The proposal keeps it to Omni and what Omni needs.
4. For Frigate: keep the Coral, or detect with OpenVINO on the iGPU (no Coral driver to carry)? Does the Optiplex's PCIe slot
   see both Edge TPUs on the dual card? Many slots only expose one.
5. Is the `rpi` host in the Ansible inventory the spare Pi 4, or another Pi?
