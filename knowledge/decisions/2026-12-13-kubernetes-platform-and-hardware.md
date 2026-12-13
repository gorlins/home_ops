---
type: Decision
title: "Proposed: one Kubernetes cluster on Talos, managed from git without Omni"
description: "Draft, not decided: converge on the Talos cluster, replace talhelper with talstomize + talosctl, retire the k3s cluster, and put the Optiplex back into Proxmox/Ceph."
tags: [decision, kubernetes, talos, k3s, omni, hardware]
status: draft
x-home-ops-decided: 2026-12-13
x-home-ops-confidence: inferred
generated: { by: "process:claude-code", at: "2026-12-13T14:10:58Z" }
sources:
  - id: talos-topic
    resource: ../clusters/talos-cluster.md
  - id: k3s-topic
    resource: ../clusters/k3s-cluster.md
  - id: nodes
    resource: ../hardware/nodes.md
  - id: proxmox
    resource: ../hardware/proxmox.md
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
2. **Two clusters mean two of everything**: two OS toolchains (talhelper + Talos, Ansible + MicroOS), two Flux trees
   (`kubernetes/` and `clusters/`), two ingress stacks, two monitoring stacks, with no stated reason for the second.
3. **Kernel versions now matter for Ceph.** Kernel RBD and CephFS clients need Linux 7.0+ to use the aes256k cephx keys
   the Proxmox Ceph cluster is moving to. Talos 1.13 and 1.14 ship Linux 6.18, so the Ceph CSI *node* keys can't be
   rotated yet. Talos 1.15 (rc.0 on 2026-12-09) ships Linux 7.3.8. Fedora CoreOS and MicroOS already ship 7.3; Flatcar
   still ships 6.18 in every channel.
4. **Hardware:** the Mac mini can't run Talos today (it runs MicroOS for k3s), a Raspberry Pi 4 is spare, and the
   Optiplex could go back to being a Proxmox/Ceph node (as `pve-opti`, its hostname when it was one) and host a VM. Ceph is
   nearly full (osd.8, 12 and 15 nearfull), so more OSD capacity is worth something on its own.

# Decision drivers

From the owner's stated preferences (see also [Proxmox](../hardware/proxmox.md) and [Compose stacks](../apps/compose-stacks.md)):

- **Declarative, no host-local state.** Everything about a node comes from git; secrets from SOPS or Parameter Store.
- **Few moving parts and few external dependencies.** The owner is moving off HCP Terraform for that reason, and keeps
  the Proxmox UI independent of Kubernetes. A management plane the cluster can't run without counts against an option.
- **Interchangeable Kubernetes nodes** (cattle), rebuilt rather than changed in place; stateful pets go on Ubuntu + Ansible.
- **Kernel 7.0+ on any node that mounts Ceph** with the kernel client.
- **Upgrades driven by Renovate**, one node at a time.
- One person runs all of this in spare time, so every extra toolchain costs.

# Considered options

**Platform**

1. **Talos only.** Keep the Talos cluster as the one cluster; retire k3s.
2. **k3s only**, on an immutable OS (Fedora CoreOS, MicroOS, or Flatcar); move the Talos apps over and retire Talos.
3. **Keep both** clusters, each with a stated purpose.

**How Talos is managed** (options 1 and 3)

- a. **talstomize + talosctl**: the closest replacement for talhelper (a declarative node list, layered patches, SOPS
  for the secrets bundle, `build`, `apply` and `diff`). Upgrades stay `talosctl upgrade`, driven by Renovate as now.
- b. **topf**: bootstraps, applies and resets clusters from patch templates; larger user base (PostFinance), but its
  README doesn't cover SOPS, diffs or upgrades.
- c. **Terraform `siderolabs/talos` provider**: `modules/talos_cluster` exists but is commented out. Plan/apply gives a
  diff, but Talos secrets land in Terraform state, whose backend is undecided, and VMs and their config would share a
  plan that can replace VMs (see AGENTS.md on Terraform destroying data).
- d. **Omni, self-hosted** (`stacks/omni`): declarative cluster templates (`omnictl cluster template sync`), rolling
  upgrades, a UI, and a Proxmox infrastructure provider that can create the VMs. Free for a home lab under the BSL
  (non-production use).
- e. **Omni SaaS Hobby**: $10/month, up to 10 nodes, one user.
- f. **Plain `talosctl` with patch files** and a Taskfile, no generator.

**OS for k3s** (options 2 and 3)

- Fedora CoreOS: kernel 7.3, Ignition/Butane, Zincati auto-updates; `coreos.tf` and `butane/` already exist.
- openSUSE MicroOS: kernel 7.3, what the k3s cluster runs today, configured by Ansible after install.
- Flatcar: Ignition like CoreOS, but kernel 6.18 in every channel, so no aes256k (ruled out for the SMB gateway for the
  same reason).

# Proposed outcome

**Option 1 with management option a**, plus the hardware plan below. This is the agent's recommendation, not a decision.

Why Talos over k3s:

- Every app already runs on Talos. Moving to k3s means moving Authentik, Gitea, Immich, CloudNativePG, Ceph CSI and the
  rest, for a platform that is no more declarative: k3s nodes still need an OS toolchain (Butane or Ansible) and a host
  to patch, where Talos has neither.
- The kernel gap closes with Talos 1.15, which Renovate will bring in once it is released.
- The Secure Boot + TPM path (and disk encryption later) only exists on Talos.
- What k3s would buy: running on the Mac mini, and choosing the kernel independently of Sidero's release schedule.
  Neither outweighs migrating every app. The Mac mini can still contribute (see the hardware plan).

Why not keep both: no purpose for the k3s cluster has been recorded, and "learning" or "a second failure domain" don't
justify doubling every toolchain while it holds no apps. Retiring it frees `uk3s-1..3`'s resources on Proxmox and
removes Ansible's k3s roles, the MicroOS template, and `clusters/k3s`. The `clusters/` layout it pioneered stays the
target layout for the Talos cluster ([Flux and repo layout](../gitops/flux.md)), so a second cluster can be added again
later without redesign. Following the owner's no-hanging-branches rule, what it taught (k3s roles, Cilium Gateway) is
kept as knowledge, with the code disabled or archived rather than lost.

Why talstomize over Omni:

- **Omni self-hosted is another stateful service that owns the cluster.** Talos nodes connect to it over SideroLink, and
  day-2 work goes through it. It needs its own backups, auth (Dex is already in `stacks/omni`) and a host outside the
  cluster, i.e. another Docker pet. That is the opposite of fewer moving parts, for a cluster of seven nodes.
- Omni's strengths (machine pools, auto-provisioning VMs, fleet upgrades, many clusters) pay off at a scale this lab
  doesn't have. With one cluster, Renovate + `talosctl upgrade` already gives one-node-at-a-time upgrades.
- The BSL allows personal home-lab use for free, but Sidero's guidance counts hosting or supporting any environment
  your own operations depend on as production use. A home lab the household relies on sits in a grey zone that's worth
  not having to think about.
- **Omni SaaS** is an external dependency for managing a LAN-only cluster, against the direction of moving off HCP.
- Omni stays the fallback if the lab grows to several clusters or wants VMs auto-provisioned.

Why talstomize over the others:

- It is the closest to talhelper (node list + role and node patches + SOPS secrets), so the migration is mostly renaming
  `talconfig.yaml` and keeping `talos/patches/` as they are. Its `diff` can run in CI to show drift between git and the
  nodes, which talhelper never had.
- topf is more mature, but doesn't handle SOPS or diffs. Terraform puts the Talos PKI in state and couples config with VM
  lifecycle. Plain `talosctl` works but means writing a generator again.
- Risk: talstomize is young (around 40 stars). If it is abandoned too, its output is plain Talos config, so falling back
  to plain `talosctl` (option f) costs little. That is the reason to prefer it over a richer tool.

## Hardware plan

| Machine | Today | Proposed | Why |
|---|---|---|---|
| `pve-1..3` | Proxmox + Ceph | Unchanged | Hosts the control planes and workers as VMs. |
| Dell Optiplex | Bare-metal Talos worker `talos-opti` (iGPU, not used by any app in the repo) | **Back to Proxmox + Ceph as `pve-4`** (it was `pve-opti`), with its disks as OSDs, hosting a Talos worker VM | Adds OSD capacity while Ceph is nearfull, and one fewer bare-metal special case (no non-Secure-Boot node, no separate schematic). If an app needs the iGPU, pass it through to the VM. |
| Mac mini (2018, T2) | k3s server on MicroOS | **Proxmox compute node** without OSDs, hosting a Talos worker VM, *if* Proxmox runs on it; otherwise a Docker/utility host | It can't run Talos on bare metal, but a VM on it can. Its only disk is the internal Apple SSD, so no OSD. |
| Raspberry Pi 4 | Spare (a `rpi` host is in the Ansible inventory) | **Proxmox QDevice** (corosync quorum vote) if the Proxmox node count becomes even | Four Proxmox nodes split 2–2 lose quorum; a QDevice breaks the tie. Not a Kubernetes node: one arm64 node adds multi-arch images and little capacity. |
| `vault` (Protectli) | Proxmox Backup Server | Unchanged | |
| Home Assistant | VM on Proxmox, not yet in Terraform | Unchanged; stays a VM outside Kubernetes | Not part of this decision. Importing it into Terraform, and what (if anything) Ansible should manage, is separate work. |

With the Optiplex and the Mac mini both added, Proxmox has five nodes and needs no QDevice; with only the Optiplex,
four nodes plus the Pi.

The Talos cluster ends up as 3 control planes and 4–5 workers, all VMs, all Secure Boot, one image schematic.

# Consequences

- Good: one platform, one OS toolchain for Kubernetes, one Flux tree to converge on. Every node is a VM that Terraform
  builds and Proxmox can snapshot.
- Good: aes256k for every Ceph client once Talos 1.15 is in, so `--restrict-ciphers` becomes possible after the Docker
  hosts move too.
- Good: more Ceph capacity from the Optiplex's disks.
- Bad: the Talos cluster depends entirely on Proxmox (it already mostly does). A Proxmox-wide outage takes everything down.
- Bad: Talos management stays a manual `apply` from a workstation, not reconciled by a controller (the same as now).
- Bad: dependence on Sidero Labs for the OS and its kernel schedule, and on a young tool (talstomize).
- Bad: re-installing the Optiplex as Proxmox means draining `talos-opti` and rebalancing Ceph. The Mac mini leaves k3s.

# Questions for the owner

1. What stops the Mac mini running Talos: booting with the T2, the Apple NVMe, the 10 GbE NIC, or something else? And
   would Proxmox run on it?
2. Does any app need the Optiplex's iGPU (Immich ML or transcoding, Jellyfin, Frigate)? Nothing in the repo uses it.
3. Was the k3s cluster for anything beyond trying k3s and the `clusters/` layout? Does anything live on it that isn't in git?
4. Is the `rpi` in the Ansible inventory the spare Pi 4, and is it running anything (Home Assistant was in the old inventory)?
5. How much data disk does the Optiplex have, and is it SSD? That decides whether it is worth an OSD.
6. Is the Omni grey zone a concern, or is the bigger worry its being one more stateful service?
