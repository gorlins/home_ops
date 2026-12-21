# A Proxmox VM that boots Talos in maintenance mode, ready for a machine config: an Image Factory image for its
# schematic, imported into a vm_from_image VM. It knows nothing about clusters (see modules/talos_cluster).
#
# A NIC with a cidr gets the static address <VM ID> in that subnet (10.x.y.<VM ID>, knowledge/networking/lan.md), set on
# the cloud-init drive: Talos's nocloud image reads it in maintenance mode, so it's known before the first config and
# needs no DHCP reservation. A NIC without one uses DHCP.

terraform {
  required_providers {
    proxmox = {
      source = "bpg/proxmox"
    }
    talos = {
      source = "siderolabs/talos"
    }
  }
}

# Unless given, the VM ID is the lowest free one at creation (Proxmox's own rule), chosen here because the address
# derives from it and goes on the same VM's cloud-init drive. It's kept once chosen. Two new VMs in one apply would pick
# the same ID: add them one apply at a time, or pass vm_id. LXC containers share the ID space but aren't listed.
data "proxmox_virtual_environment_vms" "all" {}

resource "terraform_data" "vm_id" {
  input = coalesce(var.vm_id, min(setsubtract(range(100, 255), data.proxmox_virtual_environment_vms.all.vms[*].vm_id)...))

  lifecycle {
    ignore_changes = [input]
  }
}

locals {
  vm_id = terraform_data.vm_id.output
  ips   = [for n in var.networks : n.cidr == null ? null : cidrhost(n.cidr, local.vm_id)]
}

resource "talos_image_factory_schematic" "this" {
  schematic = var.schematic
}

data "talos_image_factory_urls" "this" {
  schematic_id      = talos_image_factory_schematic.this.id
  talos_version     = var.talos_version
  platform          = "nocloud"
  disk_image_format = "qcow2"
}

# Only the first boot uses this image; later versions arrive through the installer image (talos_cluster's talos_machine).
resource "proxmox_download_file" "image" {
  datastore_id = var.image_store
  content_type = "import"
  node_name    = var.node_name
  url          = data.talos_image_factory_urls.this.urls.disk_image_secureboot
  file_name    = "talos-${var.talos_version}-${substr(talos_image_factory_schematic.this.id, 0, 8)}-nocloud-amd64-secureboot.qcow2"

  lifecycle {
    # A newer image must not replace the VM it was imported into.
    ignore_changes = [url, file_name]
  }
}

module "vm" {
  source      = "../vm_from_image"
  node_name   = var.node_name
  name        = var.name
  vm_id       = local.vm_id
  description = var.description
  tags        = ["talos"]

  import_from  = proxmox_download_file.image.id
  datastore_id = var.datastore_id
  ha           = var.ha

  cpu_cores        = var.cpu_cores
  memory           = var.memory
  memory_floating  = null
  boot_disk        = { size = var.boot_disk_gib }
  additional_disks = var.additional_disks

  network_devices = [for i, n in var.networks : {
    bridge  = n.bridge
    vlan_id = n.vlan_id
    mtu     = n.mtu
    address = n.cidr == null ? "dhcp" : "${local.ips[i]}/${split("/", n.cidr)[1]}"
    gateway = n.gateway
  }]
  initialization    = true  # the cloud-init drive, for the addresses only
  pre_enrolled_keys = false # Talos enrolls its own Secure Boot keys
}
