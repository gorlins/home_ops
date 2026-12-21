---
type: Decision
title: Terraform builds the mgmt Talos node and owns its config, with the PKI kept out of state
description: The mgmt cluster's single Talos VM, its machine config, OS and Kubernetes upgrades are Terraform resources (siderolabs/talos provider); its PKI is a SOPS-encrypted talosctl bundle read ephemerally, so it never enters the Terraform state. Replaces talstomize in the platform draft.
tags: [decision, talos, terraform, kubernetes, secrets]
status: stable
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T16:54:00Z" }
sources:
  - id: platform-draft
    resource: 2026-12-13-kubernetes-platform-and-hardware.md
  - id: talos-vm
    resource: ../../modules/proxmox/talos_vm
  - id: talos-cluster
    resource: ../../modules/talos_cluster
  - id: mgmt-talos
    resource: ../../clusters/mgmt/talos
  - id: talos-provider-ephemeral
    resource: https://registry.terraform.io/providers/siderolabs/talos/latest/docs/guides/using_ephemeral_resources
    title: Using ephemeral resources in the Talos provider
---

# Context and problem

Omni can't manage the cluster it runs on, so the `mgmt` cluster's one Talos node needs its own toolchain
([platform draft](2026-12-13-kubernetes-platform-and-hardware.md), which proposed talstomize). talhelper, which
configures today's Talos cluster, is archived.

# Decision drivers

- Declarative, including upgrades.
- No new single-maintainer tool (owner, 2026-12-21).
- No cluster secrets in the Terraform state, whose backend is still undecided.
- Few toolchains: Terraform already builds every Proxmox VM.

# Considered options

1. **Terraform with Sidero's `siderolabs/talos` provider**, PKI from SOPS through ephemeral resources and write-only arguments.
2. **talstomize** (or topf) plus `talosctl`.
3. **Plain `talosctl`** with patch files and a Taskfile.

# Outcome

Option 1 (owner, 2026-12-21). Since 0.12 the provider manages a node declaratively: `talos_machine` applies the config and
upgrades the OS when the installer image changes, and `talos_cluster` bootstraps etcd and runs `upgrade-k8s` when the
Kubernetes version changes. The PKI is a `talosctl gen secrets` bundle in SOPS (`clusters/mgmt/talos/secrets.enc.yaml`, admin key),
decrypted by the `sops_file` ephemeral resource; the machine config and the client config are ephemeral resources built
from it and passed through `*_wo` arguments, so the state holds only hashes. The VM, its config and its upgrades are one
`terraform apply`, next to the other VMs. The node's static address is set on the VM's cloud-init drive and read by
Talos's `nocloud` image, so it is declared once in Terraform rather than as a DHCP reservation on the router. The node
keeps Talos's default networking: on one node another CNI has nothing to add.

talstomize is a one-person project and would be a new tool for one node. Plain `talosctl` isn't declarative: nothing
notices drift or drives upgrades.

# Consequences

- Good: Sidero-maintained tooling only; no new tool.
- Good: no cluster secret in the state, wherever the backend ends up.
- Good: talosconfig and kubeconfig are derived from the bundle when needed, never stored.
- Bad: the bundle is generated once by hand and must stay backed up offline; regenerating it means a new cluster.
- Bad: write-only inputs mean a plan can't show config diffs, only that the config hash changed.
- Bad: Terraform must reach the node's Talos API to plan, so a `terraform apply` for any VM touches this node too.
