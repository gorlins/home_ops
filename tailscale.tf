# Tailscale: the tailnet's policy file and DNS, so the admin laptop works away from home as it does on the LAN
# (knowledge/networking/remote-access.md). Backup to UniFi Teleport, on trial. The subnet routers are the Proxmox
# hosts (ansible/roles/tailscale); devices themselves aren't managed here.
# TODO: remove with ansible/roles/tailscale if Teleport alone proves enough after the 2026-12 trip
# (knowledge/decisions/2026-12-20-tailscale-backup-on-trial.md).
#
# Credentials: like aws.tf, the provider uses the admin's own credential from the environment, never one in this repo:
#   export TAILSCALE_API_KEY=tskey-api-...   # Settings > Keys > Generate API key; short expiry, revoke when done
# Without it, `terraform plan` fails for the whole workspace.

locals {
  # Keep in sync with home_domain (ansible/inventory/group_vars/all.yml).
  home_domain = "soybagel.com"
  # The UniFi gateway on the management VLAN: it answers LAN names (hosts, VMs) and forwards the rest of the domain to
  # k8s-gateway, so the laptop resolves exactly as on the LAN.
  lan_dns = "192.168.1.1"
  # Keep in sync with tailscale_advertise_routes (ansible/roles/tailscale/defaults/main.yml).
  lan_routes = ["192.168.1.0/24", "10.10.10.0/24"]
}

provider "tailscale" {}

# The whole policy file. Anything set in the admin console's policy editor is overwritten on the next apply.
resource "tailscale_acl" "policy" {
  overwrite_existing_content = true # the policy lives here; a fresh tailnet's default policy needs no import
  acl = jsonencode({
    tagOwners = {
      # The subnet routers. Admins own the tag, so an OAuth client created by an admin can be given it.
      "tag:router" = ["autogroup:admin"]
    }
    autoApprovers = {
      # The routers' routes are approved without a click in the console.
      routes = { for r in local.lan_routes : r => ["tag:router"] }
    }
    grants = [
      {
        # Members reach the LAN through the routers. The tailnet has one member (the owner); adding anyone is a
        # deliberate invite.
        src = ["autogroup:member"]
        dst = local.lan_routes
        ip  = ["*"]
      },
      {
        # A member's own devices reach each other.
        src = ["autogroup:member"]
        dst = ["autogroup:self"]
        ip  = ["*"]
      },
      # The routers get no grant: they forward the laptop's traffic but never start connections into the tailnet.
    ]
  })
}

# Names under the domain go to the LAN's DNS, through the routers.
resource "tailscale_dns_split_nameservers" "lan" {
  domain      = local.home_domain
  nameservers = [local.lan_dns]
}

# Short names (pve-1, omv) resolve as on the LAN; Ansible's inventory uses them.
resource "tailscale_dns_search_paths" "lan" {
  search_paths = [local.home_domain]
}
