---
type: Decision
title: "Rejected: Tailscale subnet routers on the Proxmox hosts as a backup to Teleport"
description: "A second remote-access path through Tailscale on every Proxmox host was drafted and not adopted: Teleport worked from outside on laptop and phone, and remote access isn't critical enough to justify the extra moving parts. The draft is in PR 399's history."
tags: [decision, network, vpn, tailscale]
status: deprecated
x-home-ops-decided: 2026-12-20
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T02:02:14Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T02:03:16Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../networking/remote-access.md
  - id: draft
    resource: https://github.com/gorlins/home_ops/pull/399
    title: PR 399, with the drafted Ansible role and tailscale.tf in its history
---

# Context and problem

The admin laptop's remote access is [UniFi Teleport](2026-12-20-remote-access-through-unifi-teleport.md). It depends
on Ubiquiti's cloud and on WireGuard's UDP getting through. The question was whether to add a second, independent path.

# Considered options

1. **Tailscale on every Proxmox host** as subnet routers for the management VLAN and Cluster Public (an Ansible role),
   with the tailnet policy, split DNS to the gateway and the search path in Terraform.
2. **Tailscale operator's Connector in the Talos cluster.**
3. **No backup:** Teleport only.

# Outcome

**Option 3** (the owner, 2026-12-20, after a day of using Teleport away from home: "VPN isn't critical anyway, so not worth the effort").

- Teleport worked from outside on both the laptop and a phone.
- Option 1's real gains are networks that block UDP (Tailscale falls back to HTTPS relays) and independence from
  Ubiquiti's cloud. Neither justifies a VPN client on every hypervisor, a join credential in Parameter Store, and a
  Terraform provider that needs an API key on every `plan`, for access that isn't critical.
- Option 2's routers would sit on Cluster Public, which shouldn't reach management, and fail when the cluster does.

**Revisit** if travelling somewhere that filters VPN traffic heavily, or if remote access becomes critical. Option 1 was
fully drafted (role, `tailscale.tf`, setup steps) in PR 399's history and can be restored from there.

# Consequences

- Good: nothing new runs on the hypervisors, and Terraform keeps needing no third-party login.
- Bad: one remote-access path; if Teleport or Ubiquiti's cloud is down while away, there is none.
