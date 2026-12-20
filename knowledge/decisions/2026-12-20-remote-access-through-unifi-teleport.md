---
type: Decision
title: Remote admin access through UniFi Teleport
description: "The admin laptop reaches the LAN from anywhere through UniFi Teleport on the gateway: no code, no inbound port, every VLAN and LAN DNS as at home. Tailscale and the UniFi WireGuard server were considered; Tailscale may follow as a backup. Public apps for family stay on the Cloudflare tunnel."
tags: [decision, network, vpn, unifi, security]
status: stable
x-home-ops-decided: 2026-12-20
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-20T19:34:20Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T19:37:36Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../networking/remote-access.md
---

# Context and problem

There was no remote access: internal apps and the management plane were reachable only from the LAN, and public apps
only through the Cloudflare tunnel. A VPN had been considered and not tried, because family members shouldn't need one
([Ingress and DNS](../networking/ingress-and-dns.md)). The owner travels abroad and wants the admin laptop to work as if
it were at home: `git push` to Gitea, Ansible against the Proxmox hosts and VMs by their short names, and so on.
Phones don't need it.

# Decision drivers

- Nothing exposed directly: no inbound port on the WAN ([Exposure](../security/exposure.md)).
- Reaches the management VLAN and resolves LAN names, without new inter-VLAN paths ([LAN and VLANs](../networking/lan.md)).
- Still works when Kubernetes or a Proxmox host is down, since that's when remote access matters most.
- Free, and as little to run as possible.

# Considered options

1. **UniFi Teleport** (WiFiman client): the gateway's own WireGuard VPN, brokered through Ubiquiti's cloud.
2. **Tailscale on every Proxmox host** as subnet routers (Ansible), with the tailnet policy and DNS in Terraform.
3. **Tailscale operator's Connector in the Talos cluster.**
4. **UniFi WireGuard VPN server.**
5. **Cloudflare Access / WARP.**

# Outcome

**Option 1** (the owner, 2026-12-20).

- The gateway already routes every VLAN and answers LAN DNS, so the laptop sees the network as it does at home with
  nothing new to run, patch or keep in git. It opens no port and works behind CGNAT.
- Option 2 handles networks that block UDP better, through Tailscale's HTTPS relays, and doesn't depend on Ubiquiti's
  cloud, but adds a client on every hypervisor, a credential in Parameter Store, and a provider every `terraform plan`
  needs. Built-in comes first; the owner wants to trial it as a backup while travelling, decided in its own record.
- Option 3 sits on Cluster Public, which shouldn't reach management, and fails when the cluster does.
- Option 4 would be the first inbound port on the WAN and needs a public IP and DDNS.
- Option 5 suits HTTP apps, not SSH or Ansible, and would put management traffic behind a third party.

# Consequences

- Good: nothing in the repo; the laptop works away from home without changes to Ansible, git remotes or DNS names.
- Bad: config lives in the UniFi controller, not git, like the rest of the network ([LAN and VLANs](../networking/lan.md)).
- Bad: depends on Ubiquiti's cloud to set up connections, and on the gateway.
- Bad: on networks that block WireGuard's UDP, Teleport may not connect.

# Confirmation

From another network (a phone hotspot), with Teleport on, `ssh root@pve-1` and `git push` to Gitea work (checked by
the owner, 2026-12-20). On the home LAN itself the laptop's Teleport tunnel drops; that is expected and doesn't matter.
