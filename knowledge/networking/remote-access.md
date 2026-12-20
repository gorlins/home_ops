---
type: Platform Component
title: Remote access
description: How the admin laptop works away from home as on the LAN. UniFi Teleport, with Tailscale subnet routers on the Proxmox hosts as a backup on trial; setup and tests.
tags: [network, vpn, unifi, remote-access]
generated: { by: "process:claude-code", at: "2026-12-20T19:39:09Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T19:37:36Z", x-home-ops-via: pr }
sources:
  - id: role
    resource: ../../ansible/roles/tailscale
  - id: tailnet
    resource: ../../tailscale.tf
---

# Current state

Remote access is for the owner's laptop, through **UniFi Teleport**, set up in the UniFi controller (not in this repo).
Family use public apps through the Cloudflare tunnel ([Ingress and DNS](ingress-and-dns.md)). Neither path opens a port
on the WAN.

With Teleport on, the laptop's traffic to the LAN goes through the gateway, so it reaches every VLAN the gateway lets
the Teleport network reach, and uses the gateway's DNS: LAN names resolve there, and the rest of the domain is forwarded
to k8s-gateway, so Gitea and the other internal apps resolve to `envoy-internal` as at home.

## Backup: Tailscale (on trial)

Every Proxmox host runs Tailscale as a subnet router for the management VLAN and Cluster Public
([`ansible/roles/tailscale`](../../ansible/roles/tailscale), in `playbooks/proxmox.yml`).
[`tailscale.tf`](../../tailscale.tf) approves those routes, lets members use them, and sends DNS for the domain to the
UniFi gateway with the domain as search path, so names resolve as over Teleport. It stays only if the trip shows it is
needed.

# Setup (owner, once, from home)

Teleport:

1. In UniFi Network, Settings > VPN > Teleport: enable it, and generate an invite link.
2. Install WiFiman on the laptop and open the link in it.
3. Check that the Teleport network may reach the management VLAN and Cluster Public (Ansible targets, 10.10.10.2 and .3).
4. **Test** from another network (a phone hotspot), with Teleport on:
   - `ssh root@pve-1` (short name, as Ansible's inventory uses it). If only `pve-1.${SECRET_DOMAIN}` resolves, the
     VPN doesn't pass the search domain: add the domain as a search domain on the laptop.
   - `git push` to Gitea.

Test only from outside: on the home LAN the laptop's tunnel loops back to its own gateway and drops.

Tailscale:

1. Sign up (free personal plan) and install the client on the laptop.
2. With `TAILSCALE_API_KEY` exported (see the top of `tailscale.tf`), `terraform apply`, and check the plan only touches
   `tailscale_*` resources. This creates `tag:router`.
3. In the admin console, create an OAuth client (Settings > Trust credentials) with the Auth Keys write scope and tag
   `tag:router`. Store its secret as the SecureString parameter `/home-ops/ansible/tailscale/TS_AUTHKEY`; it is read only
   when a host first joins.
4. `ansible-playbook ansible/playbooks/proxmox.yml`.
5. Test as for Teleport, with Teleport off.

# Decisions

- [Tailscale on the Proxmox hosts as a backup, on trial](../decisions/2026-12-20-tailscale-backup-on-trial.md) (2026-12-20)
- [Remote admin access through UniFi Teleport](../decisions/2026-12-20-remote-access-through-unifi-teleport.md) (2026-12-20)
