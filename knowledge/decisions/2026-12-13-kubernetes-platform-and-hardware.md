---
type: Decision
title: "Proposed: Talos clusters managed by Omni from a small management cluster"
description: "Draft, not decided: a single-node Talos management cluster in a Proxmox HA VM runs Omni; Omni manages a Talos prod cluster and an on-demand Talos dev cluster; the k3s cluster is retired."
tags: [decision, kubernetes, talos, k3s, omni, hardware]
status: draft
x-home-ops-decided: 2026-12-13
x-home-ops-confidence: inferred
generated: { by: "process:claude-code", at: "2026-12-13T23:58:49Z" }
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

## Bare-metal inventory

Every physical machine, and the one platform it runs directly. VMs, and apps on Kubernetes, are not listed: they are
placed by Proxmox HA or the scheduler, not tied to a machine. The current state is also in [Nodes](../hardware/nodes.md).

| Machine | Runs directly today | Runs directly in this proposal | Why |
|---|---|---|---|
| `pve-1` | Proxmox VE + Ceph | Unchanged | Not x86-64-v3, so v3-only VMs avoid it (`racks_v3` HA rule). |
| `pve-2` | Proxmox VE + Ceph | Unchanged | |
| `pve-3` | Proxmox VE + Ceph | Unchanged | Builds the VM templates; preferred holder of the Proxmox VIP. |
| Dell Optiplex 7040 | Talos (bare-metal worker `talos-opti`) | **Proxmox VE + Ceph**, as `pve-opti` again | No bare-metal Kubernetes node. Today it adds little Ceph capacity (a 500 GB NVMe and 120 and 250 GB SATA SSDs), but it has four SATA bays, two free: with 1 TB SSDs in them it becomes a small Ceph node like the others (ZFS mirror for boot, 1 TB SSDs as OSDs). Its iGPU and dual Coral Edge TPU card are passed through to one `prod` worker VM for Frigate (planned), defined by an Omni machine class. That VM can't move hosts, which is inherent to Frigate needing this hardware; nothing else in `prod` depends on it. Talos builds `i915` and `gasket-driver` for current kernels (checked 2026-12-13: Sidero patches Google's archived gasket driver for Linux 6.12, 6.13+ and 7.1+; on Ubuntu it would be an unmaintained DKMS package or a community fork). |
| Dell Optiplex 7050 Micro | openSUSE MicroOS + k3s | **Proxmox VE, compute only** | Same role as the Mac mini: runs Talos VMs. 4 cores and 8 GB today, so it needs more RAM to be worth a node. |
| Mac mini (2018, T2) | openSUSE MicroOS + k3s server | **Proxmox VE, compute only** (no OSDs), if Proxmox runs on it; otherwise nothing | Its only disk is the internal Apple SSD, so no OSD. Talos didn't boot on it (owner, 2026-12-13). |
| Raspberry Pi 4 | Nothing (spare) | **Corosync QDevice** if Proxmox has an even number of nodes; otherwise nothing | Corosync needs an odd number of votes to survive a split. `pve-1..3` plus both Optiplexes is five nodes (no QDevice); adding the Mac mini makes six, and the Pi becomes the seventh vote. |
| `vault` (Protectli Vault) | Proxmox Backup Server | Unchanged | |

So in the proposal every physical machine runs Proxmox VE, except the backup server and possibly the Pi, and every
Kubernetes node is a Talos VM.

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
   (6 cores, 32 GB) is the stronger of the two small machines; the Optiplex 7050 Micro (4 cores, 8 GB) needs more RAM to be useful.
2. Is the Omni licensing grey zone acceptable, or is Omni SaaS Hobby preferable?
3. What else counts as "critical" for `mgmt`? The proposal keeps it to Omni and what Omni needs.
4. For Frigate: keep the Coral, or detect with OpenVINO on the iGPU (no Coral driver to carry)? Does the Optiplex's PCIe slot
   see both Edge TPUs on the dual card? Many slots only expose one.
5. Is the `rpi` host in the Ansible inventory the spare Pi 4, or another Pi?
