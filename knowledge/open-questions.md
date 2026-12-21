---
type: Backlog
title: Open questions and loose ends
description: Migrations in progress, decisions still to make, and the few facts worth recording.
tags: [backlog]
generated: { by: "process:claude-code", at: "2026-12-21T13:55:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T03:34:08Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-18T22:22:25Z", x-home-ops-via: pr }
---

# Open questions and loose ends

When one is resolved, record the outcome in the concept it concerns, add a `log.md` entry, and delete the bullet here.
This bundle doesn't try to document everything: only what is worth knowing later.

## Migrations in progress

- [ ] **Converge on `clusters/`.** Move the Talos cluster's apps out of `kubernetes/` into `clusters/<talos-cluster>/`
      plus shared `clusters/infra/`. Re-point its Flux sync path without pruning, and update `flux-local` and Renovate paths.
      ([Flux and repo layout](gitops/flux.md))
- [ ] **Move the private Ansible repo's roles in.** The inventory and layout are done ([Ansible](hardware/ansible.md)).
      The Proxmox, backup server, upgrade, VM base and Komodo roles are done. The rest still need porting, each with its secrets moved to SOPS
      or out of git; then archive the old repo.
      Tag the VMs that aren't built by Terraform. ([External services](hardware/external-services.md))
- [ ] **Move CephFS users off the root into subvolumes.** Proxmox keeps the root; the NAS and Docker hosts move to
      one mount per subvolume, in groups by data type (`share`, `apps`, `csi`). ([CephFS layout](storage/cephfs.md))
- [ ] **Prune what doesn't add value.** Delete `archived/observability/` and other template leftovers that do nothing useful.
      ([Monitoring](observability/monitoring.md))
- [ ] **Replace the template `README.md`** with a short description of this lab that links to `knowledge/`.
- [ ] Empty files at the repo root: `config_rook_external.sh`, `mtest.yaml`.

## Decisions to make

- [ ] **One Gateway API implementation for both clusters that does forward auth.** Forward auth is the only reason Traefik
      still runs on Talos. The candidates are Envoy Gateway (`SecurityPolicy` ext auth), Traefik (k3s default, ForwardAuth
      middleware) and Cilium Gateway (no ext auth). Simplest wins. ([Ingress and DNS](networking/ingress-and-dns.md))
- [ ] **Identity provider.** Keep Authentik, or move to something simpler (Dex, Authelia), possibly with a Samba AD DC
      and social logins. Best decided together with the gateway, since both affect forward auth. ([Identity](security/identity.md))
- [ ] **Replace talhelper (archived 2026-08-26).** Draft: [Talos clusters managed by Omni from a small management cluster](decisions/2026-12-13-kubernetes-platform-and-hardware.md). Manage Talos with Omni or Terraform (`talos.tf` and `modules/talos_cluster` already exist),
      or drop Talos for k3s. Whatever is picked decides the fate of `stacks/omni` and the Terraform Talos module.
      ([Talos cluster](clusters/talos-cluster.md))
- [ ] **The storage split, workload by workload.** Draft: [Ceph for critical data, Longhorn for cluster-local data](decisions/2026-12-21-storage-split-ceph-critical-longhorn-local.md).
      Open: Gitea's repositories, Immich on RBD or CephFS, CloudNativePG's class, which disks Longhorn gets, the off-site rule.
- [ ] **Storage network** (10.10.11.0/24, MTU 9000, the Ceph network): commented out on every Talos worker. It's only useful if
      Rook or Longhorn get a dedicated storage NIC, which needs Multus working with Cilium. ([Cilium](networking/cilium.md))
- [ ] **What the k3s cluster is for.** ([k3s cluster](clusters/k3s-cluster.md))
- [ ] **k3s nodes on Fedora CoreOS?** Interchangeable nodes suit CoreOS's rebuild-to-change model; `coreos.tf` is kept
      switched off for this. ([Proxmox](hardware/proxmox.md))
- [ ] **Gitea vs. self-hosted GitLab** for sensitive repos, given GitLab's better MCP/Claude support. Probably overkill. ([Gitea](apps/gitea.md))
- [ ] **Paperless and Nextcloud AIO in Kubernetes?** Paperless has no official chart. Nextcloud's Helm release lacks AIO features
      such as backup. ([Compose stacks](apps/compose-stacks.md))
- [ ] **One Cloudflare tunnel or two?** Docker apps and the cluster each have their own. Merging them would be simpler, but Docker apps
      would then depend on Kubernetes. ([Compose stacks](apps/compose-stacks.md))
- [ ] **CoreDNS**: the Flux app and the helmfile bootstrap entry are both commented out, so Talos's built-in CoreDNS is in use.
      If that's intended, delete `kubernetes/apps/kube-system/coredns`.
- [ ] **Headlamp in the cluster**: I use Headlamp locally, and couldn't get RBAC working for the in-cluster deployment.
      Is a deployed copy worth it, or should `kubernetes/apps/kube-system/headlamp` go?
- [ ] **Talos disk encryption** with the TPM, and Secure Boot for `talos-opti`. ([Talos cluster](clusters/talos-cluster.md))
- [ ] **`cnpg-system/cluster-example`**: a sample cluster that is still deployed?

## Security (design-level only)

This file is public. Findings that can be read from config are in [Exposure and threat model](security/exposure.md).
Questions about live state (ports, token scopes, firewall rules) are tracked in draft GitHub security advisories. Design choices:

- [ ] Cloudflare Access in front of public hostnames, and/or Authentik moved internal. ([Identity](security/identity.md))
- [ ] Finish the age key split: move the Talos PKI to the infra key, and rotate the Proxmox token and cloud-init password. ([Secrets](gitops/secrets.md))
- [ ] Allow only labelled namespaces on `envoy-external`, and default-deny NetworkPolicies where apps are public.
- [ ] Move credentials that work from the internet (tunnel token, B2, Cloudflare tokens, Authentik's key) out of the repo into
      AWS Parameter Store and rotate them, one app per PR. The k3s cluster doesn't read the store yet; Ansible reads it with the admin's AWS session (`traefik` role). ([Where secrets go](security/secret-inventory.md), [Secrets](gitops/secrets.md))
- [ ] **CRDs on a fresh cluster.** `cluster-apps` applies the `cnpg-backup` component's `ObjectStore` (and, once B2 moves, its `ExternalSecret`) directly,
      before the charts that define them are installed, so a cluster built from scratch would fail that apply. Add their CRDs to
      `bootstrap/helmfile.d/00-crds.yaml`, or move the component into a Flux Kustomization with `dependsOn`.
- [ ] Replace the encrypted `SECRET_DOMAIN` (inherited from the template) with a plain variable. The domain isn't secret.
- [ ] Move the Compose tunnel's routes into git, and take the email and placeholder secret out of `stacks/omni/dex.yaml`.

## Worth recording

- [ ] Date of the last **restore test** for CloudNativePG and Longhorn. ([Postgres](storage/postgres.md))
- [ ] How the **Compose stacks' data is backed up**. ([Compose stacks](apps/compose-stacks.md))
- [ ] Where **alerts** go (Alertmanager receiver, Gatus notifications), and what ships logs to Loki. ([Monitoring](observability/monitoring.md))
