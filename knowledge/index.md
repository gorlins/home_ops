---
okf_version: "0.3"
title: Home Ops knowledge
description: How this homelab is built and why. Covers hardware, clusters, GitOps, networking, storage, security, observability and apps, with the decisions behind each.
---

# Start here

* [Overview](overview.md) - The layers, how a change reaches a cluster, request flow, where data lives
* [Conventions](conventions.md) - How the bundle is organised, concept frontmatter, and the rules every concept follows
* [Open questions](open-questions.md) - Loose ends, migrations in progress, decisions still to make

# OKF practice

* [Trust and verification](okf/trust.md) - What counts as verified (merge to main, explicit review, per decision) and how agents read trust
* [Recording decisions](okf/decision-records.md) - Immutable, dated decision records in MADR shape, superseded by later records, with a live index
* [Current decisions](decisions/index.md) - Live index: every decision in force that has its own record, with its outcome

# Hardware

* [Nodes](hardware/nodes.md) - Every machine in both clusters, with IPs, roles and disks
* [Proxmox](hardware/proxmox.md) - Hypervisor cluster, its Ceph storage, and the Terraform-built VM templates
* [Ansible](hardware/ansible.md) - How non-Talos hosts are configured, and the static + Proxmox-tag inventory
* [Terraform state](hardware/terraform-state.md) - State in a versioned Ceph RGW bucket, encrypted off-site copy on B2, and how to restore it
* [External services](hardware/external-services.md) - Cloudflare, Backblaze B2, AWS, GitHub

# Clusters

* [Talos cluster](clusters/talos-cluster.md) - The main cluster: Talos Linux, talhelper, Secure Boot
* [k3s cluster](clusters/k3s-cluster.md) - Second cluster on MicroOS, managed by Ansible and the clusters/ layout

# GitOps

* [Flux and repo layout](gitops/flux.md) - How git becomes cluster state, and the kubernetes/ to clusters/ convergence
* [Secrets](gitops/secrets.md) - SOPS + age
* [Renovate](gitops/renovate.md) - Automated dependency updates and auto-merge policy

# Networking

* [Cilium](networking/cilium.md) - CNI, kube-proxy replacement, LoadBalancer IPs
* [Ingress and DNS](networking/ingress-and-dns.md) - Gateways, Cloudflare tunnel, split DNS, certificates
* [Remote access](networking/remote-access.md) - Admin laptop away from home through UniFi Teleport
* [LAN and VLANs](networking/lan.md) - Network segments and how they should be isolated (draft)

# Storage

* [Storage classes](storage/storage-classes.md) - Proxmox Ceph via Rook, Longhorn, local-path, and what each is for
* [CephFS layout](storage/cephfs.md) - Who mounts what on CephFS, and the plan to make every non-Proxmox mount a subvolume
* [Postgres](storage/postgres.md) - CloudNativePG per app, with barman-cloud backups to B2

# Security

* [Exposure and threat model](security/exposure.md) - What is reachable from where, security principles, findings from config
* [Where secrets go](security/secret-inventory.md) - Which kind of secret goes in which store, and the few kept by hand
* [Identity and SSO](security/identity.md) - Authentik, Dex
* [Unofficial and single-maintainer dependencies](security/third-party-dependencies.md) - Third-party charts, images, tools and providers, why each is used, and the way off it

# Observability

* [Monitoring](observability/monitoring.md) - Prometheus, Grafana, Loki, Gatus

# Apps

* [Gitea](apps/gitea.md) - Self-hosted git and the Actions runner
* [Compose stacks](apps/compose-stacks.md) - Services kept outside Kubernetes
