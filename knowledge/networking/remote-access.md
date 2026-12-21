---
type: Platform Component
title: Remote access
description: How the admin laptop works away from home as on the LAN, through UniFi Teleport on the gateway; setup and how to test it.
tags: [network, vpn, unifi, remote-access]
generated: { by: "process:claude-code", at: "2026-12-21T02:02:14Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-21T02:03:16Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-20T19:37:36Z", x-home-ops-via: pr }
---

# Current state

Remote access is for the owner's laptop, through **UniFi Teleport**, set up in the UniFi controller (not in this repo).
Family use public apps through the Cloudflare tunnel ([Ingress and DNS](ingress-and-dns.md)). Neither path opens a port
on the WAN.

With Teleport on, the laptop's traffic to the LAN goes through the gateway, so it reaches every VLAN the gateway lets
the Teleport network reach, and uses the gateway's DNS: LAN names resolve there, and the rest of the domain is forwarded
to k8s-gateway, so Gitea and the other internal apps resolve to `envoy-internal` as at home.

# Setup (owner, once, from home)

1. In UniFi Network, Settings > VPN > Teleport: enable it, and generate an invite link.
2. Install WiFiman on the laptop and open the link in it.
3. Check that the Teleport network may reach the management VLAN and Cluster Public (Ansible targets, 10.10.10.2 and .3).
4. **Test** from another network (a phone hotspot), with Teleport on:
   - `ssh root@pve-1` (short name, as Ansible's inventory uses it). If only `pve-1.${SECRET_DOMAIN}` resolves, the
     VPN doesn't pass the search domain: add the domain as a search domain on the laptop.
   - `git push` to Gitea.

Test only from outside: on the home LAN the laptop's tunnel loops back to its own gateway and drops.

# Decisions

- [Rejected: Tailscale on the Proxmox hosts as a backup](../decisions/2026-12-20-tailscale-backup-rejected.md) (2026-12-20)
- [Remote admin access through UniFi Teleport](../decisions/2026-12-20-remote-access-through-unifi-teleport.md) (2026-12-20)
