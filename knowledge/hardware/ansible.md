---
type: Platform Component
title: Ansible
description: How non-Talos hosts are configured with Ansible, and how the inventory combines static bare metal with Proxmox VMs discovered by tag.
tags: [ansible, inventory, proxmox, iac]
generated: { by: "process:claude-code", at: "2026-12-21T15:25:37Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T13:15:50Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-21T11:55:47Z", x-home-ops-via: pr }
sources:
  - id: ansible-dir
    resource: ../../ansible
  - id: ansible-cfg
    resource: ../../ansible.cfg
  - id: sops-config
    resource: ../../.sops.yaml
---

# Current state

Ansible configures every host that isn't Talos: the Proxmox hosts, the backup server, the k3s cluster on MicroOS,
and the Debian/Ubuntu VMs. Everything lives in [`ansible/`](../../ansible), and [`ansible/README.md`](../../ansible/README.md)
covers day-to-day use.

| Inventory source | Holds | Groups |
|------------------|-------|--------|
| [`00-static.yml`](../../ansible/inventory/00-static.yml) | Bare metal (Proxmox hosts, the backup server, `rpi`, `mini`) and the k3s cluster | `bare_metal`, `proxmox`, `k3s_cluster`, ... |
| [`10-pve.proxmox.yml`](../../ansible/inventory/10-pve.proxmox.yml) | Every running Proxmox VM except templates and Talos, from the Proxmox API | `tag_<tag>` per Proxmox tag, `pve_vms` |

Plays are organised by host or host group, each listing every role its hosts need, except clusters, which get one
playbook per layer (Proxmox, Ceph, k3s)
([decision](../decisions/2026-12-18-playbooks-per-host-or-host-group.md)).
[`site.yml`](../../ansible/playbooks/site.yml) runs them all in order, k3s aside, and no host gets the same role twice
([decision](../decisions/2026-12-21-one-site-playbook-each-role-once.md)).

| Playbook | Hosts | Roles |
|----------|-------|-------|
| [`site.yml`](../../ansible/playbooks/site.yml) | Everything below except `update_all.yml` and `k3s/` | imports `proxmox.yml`, `ceph.yml`, `hosts.yml`, `komodo.yml` |
| [`proxmox.yml`](../../ansible/playbooks/proxmox.yml) | Proxmox nodes, the backup server | `pve`, `pbs` |
| [`ceph.yml`](../../ansible/playbooks/ceph.yml) | Proxmox nodes (run after `proxmox.yml`, which sets up nginx) | `pve_ceph` (dashboard, Ceph RGW) |
| [`update_all.yml`](../../ansible/playbooks/update_all.yml) | Proxmox nodes, then other bare metal, then `tag_debian`/`tag_ubuntu` VMs | `pve_upgrade`, `rolling_upgrade` |
| [`hosts.yml`](../../ansible/playbooks/hosts.yml) | Hosts outside any cluster or layer: `tag_debian`/`tag_ubuntu` VMs, `nextcloud-aio`, `omv` | `qemu_vm`, `common`, `nextcloud_aio`, `cephfs_client`, `omv`, `backrest` |
| [`komodo.yml`](../../ansible/playbooks/komodo.yml) | Komodo as one layer: `komodo`, `komodo_agents` (`tag_komodo_agent` VMs and `omv`) | `docker_data_disk`, `docker`, `traefik`, `komodo`, `komodo_periphery` |
| [`k3s/`](../../ansible/playbooks/k3s) | The k3s cluster | see [k3s cluster](../clusters/k3s-cluster.md) |

The roles of the old private Ansible repo are still being moved in, one PR at a time, with their secrets converted to SOPS
or moved out of git (see [open questions](../open-questions.md)). The Proxmox, backup server, upgrade, VM base and Komodo roles have moved.
Terraform-built VMs log in with the cloud-init user from Terraform's SOPS file, so there is one copy of it.

Credentials that work from the internet come from AWS Parameter Store, read on the controller with the admin's own AWS
session: `traefik` (the Cloudflare token). `certbot`, the first to do so, was removed
([OMV's certificate](../decisions/2026-12-18-omv-certificate-from-certbot-on-the-host.md), superseded by
[Traefik on each Docker host](../decisions/2026-12-18-traefik-on-each-docker-host.md)).

## How roles are written

- Use a module for every change; a `command` or `shell` task only reads state. Where no module exists, document the
  UI or CLI step instead of wrapping it.
- Generic roles (Docker, Traefik's host files) know nothing about the apps that use them; anything app-specific goes in
  that app's own role (e.g. `omv`), and the host's play composes them.
- A templated shell script over Python when Python isn't needed.
- No third-party roles or dependencies that the upstream project doesn't maintain itself.
- A role doesn't pull in a shared role (such as `docker`) through `meta/main.yml`; the play lists it. Plays name
  their hosts explicitly, without exclusions; a role in more than one play is only in plays whose hosts don't overlap.
- Variables shared across roles live in `inventory/group_vars/all.yml`, not in one role's defaults.

# Decisions

- [Proxmox node reboots live-migrate HA VMs](../decisions/2026-12-21-node-reboots-migrate-ha-vms.md) (2026-12-21)
- [One site playbook, and each host gets each role once](../decisions/2026-12-21-one-site-playbook-each-role-once.md) (2026-12-21)

## Static inventory for bare metal, Proxmox tags for VMs

- **Decided:** 2026-12-04 (owner) · **Confidence:** confirmed

**Why:** VMs come and go, and Terraform already creates and tags them in [`proxmox.tf`](../../proxmox.tf). Reading them
from the Proxmox API means a new VM needs no inventory edit, and its tags decide which playbooks apply to it.
Bare metal doesn't change often and Proxmox doesn't know about it, so it stays in a static file.

**How:** Tags are the contract between Terraform and Ansible. Each becomes a group `tag_<tag>`. Since 2026-12-18, tags only
mark broad categories (OS, `cephfs-client`, `docker-data`); a role for one machine names the host in the playbook
([decision](../decisions/2026-12-18-machine-roles-by-name-tags-for-categories.md)). Ansible has one Proxmox API token,
separate from Terraform's, with the `Administrator` role: Ansible is trusted like root on the Proxmox hosts, which it
already reaches as root over SSH (what each use needs is listed in `ansible/README.md`). If Proxmox or the token is unavailable, Ansible still runs against the static hosts.

**Previously:** the token was read-only and used by the inventory alone, until the `pve` role needed `Sys.Modify` to manage
ACME certificates (2026-12-10). The owner chose one token for all of Ansible over one per use, and broad rights over minimal ones.

**Trade-offs:** Playbooks for VMs need the Proxmox API to be up. VMs not built by Terraform need their tags set by hand.

**Previously:** One hand-written inventory, split between this repo (`inventory.yml`, k3s only) and the private repo.

## Everything under `ansible/`, with `ansible.cfg` at the root

- **Decided:** 2026-12-04 (owner) · **Confidence:** confirmed

**Why:** The repo root should hold a few top-level tools (Ansible, Terraform, Kubernetes), each easy to run from the top.
Keeping `ansible.cfg` at the root means `ansible-playbook ansible/playbooks/...` works without changing directory.

**Previously:** `inventory.yml`, `roles/`, `playbooks/` and `host_vars/` directly at the repo root.

## Ansible secrets in SOPS, not Ansible Vault

- **Decided:** 2026-12-04 (owner) · **Confidence:** confirmed

**Why:** One encryption tool for the whole repo. Vault ciphertext depends on a password, and is weaker than age once public.
Ansible secrets use the infra age key, so the Flux key in the cluster can't read them (see [Secrets](../gitops/secrets.md)).
The `community.sops` vars plugin decrypts `*.sops.yaml` in `group_vars/` and `host_vars/`. Credentials that work from the
internet stay out of git entirely (see [Where secrets go](../security/secret-inventory.md)).

**Previously:** Ansible Vault, in the private repo.

## Proxmox hosts over SSH; the API collection only for cluster objects

- **Decided:** 2026-12-08 (agent, from the owner's ask) · **Confidence:** proposed

**Why:** The Proxmox roles install packages, write nginx and systemd files, and edit `/etc/network/interfaces` on each host.
That is OS configuration, which the Proxmox API doesn't expose, so it stays as ordinary SSH tasks. The `community.proxmox`
modules manage cluster objects through the API (storage, SDN zones and VNets, HA, Ceph pools, users and ACLs, ACME certificates,
backup jobs). Those are set by hand in the UI today, so moving them into code would be new work, not a refactor, and would need
an API token that can write.

**Trade-offs:** Cluster objects stay undocumented in code until someone moves them. A write token would be a second Proxmox credential.

## Rolling upgrades wait for Ceph

- **Decided:** 2026-12-08 (agent) · **Confidence:** proposed

**Why:** The Proxmox nodes are also the Ceph cluster. Their own role, `pve_upgrade`, reboots one node at a time with `noout` set, and waits for
every OSD to be up and every placement group to be active+clean before the next. Otherwise a second node could reboot while the first
is still recovering, and I/O on the VMs would stall. Proxmox kernels don't create `/var/run/reboot-required`, so the nodes
reboot when the running kernel isn't the newest installed one. Other hosts use the generic `rolling_upgrade`.
The play runs with `serial: 1`, not `throttle: 1`: `throttle` limits each task, so all nodes rebooted back to back before any
waited for Ceph, and a run left `noout` set. `noout` is now unset right after recovery, and also from another node if
the upgrade fails.

**Trade-offs:** Each node's HA VMs are live-migrated off before it reboots and back after Ceph recovers
([Proxmox node reboots live-migrate HA VMs](../decisions/2026-12-21-node-reboots-migrate-ha-vms.md)); VMs that aren't HA
resources are shut down while it reboots.

**Previously:** The private repo rebooted nodes one at a time without waiting for Ceph, and only when `/var/run/reboot-required` existed.

## CephFS clients read their key from the cluster, and never use `client.admin`

- **Decided:** 2026-12-08 (owner) · **Confidence:** proposed

**Why:** A cephx key works from anywhere that can reach the Ceph monitors, and the admin key controls the whole cluster, so it
must not be committed in any form. A Ceph user per host, limited to CephFS (`ceph fs authorize`), means one host's key can't
touch RBD images or other users. The [`cephfs_client`](../../ansible/roles/cephfs_client) role reads that user's key and a
minimal `ceph.conf` from a Proxmox node on each run, so the repo holds no keys or monitor addresses, and a rotated key reaches
the host on the next run.
New users get `aes256k` keys, created explicitly because the cluster's preferred cipher is still `aes`; that needs Linux 7.0+
on the client, and `ceph-common` 19.2.6+/20.2.4+, which on Debian trixie comes from Proxmox's Ceph repository
(see [`ansible/README.md`](../../ansible/README.md)).

**Trade-offs:** The role needs a Proxmox node up and reachable from the controller. Users are created by hand, once.

**Previously:** The private repo kept each user's key in Ansible Vault, and `omv` mounted as `client.admin`.

## SSH keys come from cloud-init, not Ansible

- **Decided:** 2026-12-08 (agent, from the owner's ask) · **Confidence:** proposed

**Why:** Terraform gives cloud-init the admin keys (`ci.keys` in its SOPS file), so Ansible adding the same keys would be a second
list that drifts. Bare-metal keys are set at install. If bare metal ever needs managed keys, that becomes its own role that reads the
same `ci.keys` list, rather than `.pub` files in the repo.

**Previously:** The private repo's `common` role added two `.pub` files to every host.

## Komodo's secrets in SOPS

- **Decided:** 2026-12-11 (owner) · **Confidence:** confirmed

**Why:** Komodo's database lives on Docker's data disk, which moves to a rebuilt VM, and the owner wants no other state on
the VM's own disk to copy by hand. So everything in `/etc/komodo` comes from Ansible: Core's secrets are in
`host_vars/komodo.sops.yaml`, encrypted with the infra key. That follows the rule for LAN secrets, since Komodo is
LAN-only and won't be exposed to the internet (some services it deploys, such as Nextcloud, will be). Core's database
backups moved from `/etc/komodo/backups` to a named volume, onto the data disk. Agents use a privileged onboarding key, also in SOPS,
so a rebuilt agent re-registers its new key pair on its own.

**Trade-offs:** Mongo keeps the password it was created with, so `komodo_database_password` must never change on its
own. The JWT and webhook secrets would let anyone who reaches Komodo log in or trigger deploys; they are as safe as the
infra key. A privileged onboarding key can replace any Server's key in Core.

**Since 2026-12-21:** the webhook secret comes from Parameter Store instead, because GitHub's webhook reaches Komodo from
the internet ([decision](../decisions/2026-12-21-komodo-gitops-by-webhook.md)). The other secrets stay in SOPS.

**Previously:** Generated once on the host into `/etc/komodo/secrets.env` and never committed (2026-12-08), which meant
copying that file by hand whenever the VM was rebuilt. Before that, all of Komodo's secrets were in plaintext in the
private repo's `compose.env`.

## Komodo Periphery as a systemd service, from our own role

- **Decided:** 2026-12-08 (agent, within the owner's rule against outside dependencies) · **Confidence:** medium

**Why:** Komodo's docs recommend running Periphery under systemd rather than in a container, which avoids the container's
path-mapping and disk-reporting workarounds. The `komodo_periphery` role does what Komodo's own `setup-periphery.py` does, with
the version pinned to Core's (`komodo_version`) and the config templated. The owner wants no dependencies that the Komodo project
doesn't maintain. The community [`bpbradley.komodo`](https://github.com/bpbradley/ansible-role-komodo) role, which Komodo's docs
link as an example, was tried first and dropped for that reason. Agents connect out to Core, so they open no port, and the
one-time onboarding key is passed on the command line rather than committed.

**Trade-offs:** Periphery runs as root, as the official install does. Komodo publishes no checksums for its release binaries.

**Previously:** Periphery ran as a Docker container from a compose file in the private repo.
