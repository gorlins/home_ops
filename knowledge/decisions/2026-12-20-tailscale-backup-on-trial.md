---
type: Decision
title: Tailscale subnet routers on the Proxmox hosts as a backup to Teleport, on trial
description: "Every Proxmox host runs Tailscale as a subnet router for the management VLAN and Cluster Public (Ansible), with the tailnet policy and DNS in Terraform, as a second remote-access path besides UniFi Teleport. On trial during the 2026-12 trip; removed afterwards if Teleport was enough."
tags: [decision, network, vpn, tailscale]
status: stable
x-home-ops-decided: 2026-12-20
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-20T19:34:57Z" }
sources:
  - id: topic
    resource: ../networking/remote-access.md
  - id: role
    resource: ../../ansible/roles/tailscale
  - id: tailnet
    resource: ../../tailscale.tf
---

# Context and problem

The admin laptop's remote access is [UniFi Teleport](2026-12-20-remote-access-through-unifi-teleport.md). It is the
only path, and it depends on Ubiquiti's cloud and on WireGuard's UDP getting through. The owner prefers built-in tools
but wants to try a second path while travelling, and drop it if it turns out unnecessary.

# Considered options

1. **Tailscale on every Proxmox host** as subnet routers (Ansible), with the tailnet policy and DNS in Terraform.
2. **Tailscale operator's Connector in the Talos cluster.**
3. **A dedicated VM** running Tailscale.
4. **No backup.**

# Outcome

**Option 1, on trial** (the owner, 2026-12-20).

- It fails differently from Teleport: it falls back to HTTPS relays (DERP) on networks that block UDP, and doesn't depend
  on Ubiquiti's cloud.
- The Proxmox hosts sit on the management VLAN, which is meant to reach everything it administers, so routing the
  laptop's traffic from there needs no new inter-VLAN rule. All three advertise the same routes, so Tailscale fails over
  between them; none of it depends on Kubernetes. No new machine to run.
- DNS goes to the UniFi gateway with the domain as search path, so names resolve as over Teleport.
- Option 2's routers sit on Cluster Public, which shouldn't reach management, and fail when the cluster does.
- Option 3 is one more machine to patch for a trial; option 1 reuses hosts that are already up whenever anything is.
- After the trip, if Teleport was enough, remove the role and `tailscale.tf` (both carry a `TODO`) in a record that
  supersedes this one.

# Consequences

- Good: a second path with no open port, independent of Teleport's.
- Bad: Tailscale runs on the hypervisors, so its client is part of their attack surface; the routers are tagged and get
  no grant into the tailnet.
- Bad: its join credential lives in Parameter Store, and `terraform plan` needs a Tailscale API key in the environment.

# Confirmation

`pve-1`..`pve-3` appear in the tailnet tagged `tag:router` with their routes approved, and from a phone hotspot,
with Teleport off and Tailscale on, `ssh root@pve-1` and `git push` to Gitea work.
