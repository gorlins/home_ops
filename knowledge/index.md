---
okf_version: "0.3"
title: Home Ops knowledge
description: How this homelab is built and why. Covers hardware, clusters, GitOps, networking, storage, security, observability and apps, with the decisions behind each.
---

# Start here

* [Overview](overview.md) - The layers, how a change reaches a cluster, request flow, where data lives
* [Conventions](conventions.md) - How to write and update this bundle, including how decisions are recorded
* [Open questions](open-questions.md) - Loose ends, migrations in progress, decisions still to make

# OKF practice

* [Current practice](okf/current-practice.md) - Where the existing OKF guidance lives, what it says, and where it falls short
* [Merge as verification](okf/merge-as-verification.md) - Treat content merged to `main` by the owner as human-accepted (draft)
* [Verification granularity](okf/verification-granularity.md) - Verify decisions, not files; machines check facts (draft)
* [Decision records](okf/decision-records.md) - Immutable, dated decision records in MADR shape, superseded rather than edited (draft)

# Hardware

* [Nodes](hardware/nodes.md) - Every machine in both clusters, with IPs, roles and disks
* [Proxmox](hardware/proxmox.md) - Hypervisor cluster, its Ceph storage, and the Terraform-built VM templates
* [Ansible](hardware/ansible.md) - How non-Talos hosts are configured, and the static + Proxmox-tag inventory
* [External services](hardware/external-services.md) - Cloudflare, Backblaze B2, HCP Terraform, GitHub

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
* [LAN and VLANs](networking/lan.md) - Network segments and how they should be isolated (draft)

# Storage

* [Storage classes](storage/storage-classes.md) - Proxmox Ceph via Rook, Longhorn, local-path, and what each is for
* [Postgres](storage/postgres.md) - CloudNativePG per app, with barman-cloud backups to B2

# Security

* [Exposure and threat model](security/exposure.md) - What is reachable from where, security principles, findings from config
* [Secret inventory](security/secret-inventory.md) - Every credential, what it grants, how to revoke it
* [Identity and SSO](security/identity.md) - Authentik, Dex

# Observability

* [Monitoring](observability/monitoring.md) - Prometheus, Grafana, Loki, Gatus

# Apps

* [Gitea](apps/gitea.md) - Self-hosted git and the Actions runner
* [Compose stacks](apps/compose-stacks.md) - Services kept outside Kubernetes
