---
type: Decision
title: Omni runs from Sidero's Helm chart on the management cluster, not as a Komodo stack
description: Omni and its own Dex are installed by Flux from Sidero's Helm chart on the mgmt Talos cluster; the Compose stack in stacks/omni is retired once that runs.
tags: [decision, omni, talos, kubernetes, flux]
status: stable
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T17:01:00Z" }
sources:
  - id: platform-draft
    resource: 2026-12-13-kubernetes-platform-and-hardware.md
  - id: omni-app
    resource: ../../clusters/mgmt/omni
  - id: omni-stack
    resource: ../../stacks/omni
  - id: omni-deploy-readme
    resource: https://github.com/siderolabs/omni/tree/v1.15.1/deploy
    title: Omni deploy README ("We recommend using the Helm chart for all new deployments")
---

# Context and problem

The [platform draft](2026-12-13-kubernetes-platform-and-hardware.md) proposes Omni on a single-node Talos management
cluster (`mgmt`), with Omni as a Docker stack on a pet VM (`stacks/omni`, deployed by Komodo) as the fallback. Asked to
get Omni ready, the owner had to pick one of the two.

# Decision drivers

- Follow the upstream's supported path, with config close to its defaults.
- Omni must not depend on the clusters it manages, so not on `prod`.
- Declarative: Omni's config and secrets come from git.

# Considered options

1. **Helm chart on `mgmt`**, reconciled by Flux.
2. **Compose stack on an Ubuntu VM** under Proxmox HA, deployed by Komodo (refresh `stacks/omni`).

# Outcome

Option 1 (owner, 2026-12-21). Sidero's deploy README recommends the Helm chart for every new installation and says the
Compose setup "is not recommended for new installations". The chart takes Omni's config file as values, so the whole
config is in git ([`clusters/mgmt/omni`](../../clusters/mgmt/omni)); secrets and personal details (the EULA acceptance)
are merged in from a SOPS Secret. Omni gets its own Dex beside it, as the draft proposes, with a static admin user.

Option 2 needed no new cluster and reuses Komodo, which already runs, but builds on a setup Sidero is moving away from,
and Omni's flags-only Compose config would stay outside Flux.

# Consequences

- Good: Omni upgrades are chart bumps that Renovate can propose; the chart's version tracks Omni's.
- Good: `mgmt` stays close to Talos defaults: no ingress, LoadBalancer or extra CNI. Omni runs in the host network and
  serves TLS itself, as the Compose stack did; the cluster only needs cert-manager. Its state is a static local volume on the node's data disk: no storage system.
- Bad: Omni can't run until `mgmt` exists, so it waits on the VM, its Talos config and Flux bootstrap.
- Bad: Omni binds ports on the node and its WireGuard interface lives in the node's network namespace; fine on a node
  that only runs Omni. Its name needs a LAN DNS record that doesn't come from `prod`'s k8s-gateway.
