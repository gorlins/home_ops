# secrets.enc.yaml (infra key): Proxmox API token for Terraform. LAN-only. Revoke: delete the token in Proxmox.
# Target scope: a dedicated user with a privilege-separated token and only the roles Terraform needs.
# Its history before 2026-12-04 is encrypted to the Flux key, so the token should be rotated once.
ephemeral "sops_file" "secrets" {
  source_file = "secrets.enc.yaml"
  input_type  = "yaml"
}

# terraform_data_secrets.enc.yaml (infra key): the cloud-init user for templated VMs. LAN-only.
# Revoke: change the password on every VM built since. Target: SSH keys only, no password login over SSH.
# Its history before 2026-12-04 is encrypted to the Flux key, so the password should be rotated once.
data "sops_file" "secrets" {
  # ephemeral should be used where possible, but this file is used for everything else
  source_file = "terraform_data_secrets.enc.yaml"
  input_type  = "yaml"
}

provider "proxmox" {
  endpoint  = ephemeral.sops_file.secrets.data["proxmox.endpoint"]
  api_token = join("=", [ephemeral.sops_file.secrets.data["proxmox.token_id"], ephemeral.sops_file.secrets.data["proxmox.secret"]])
  # api_token = "blog_example@pam!terraform=your-api-token-secret"
  insecure = false # set to false if using a valid TLS certificate
  ssh {
    agent    = true
    username = "root" # Ensure this is NOT empty ""
  }
}

data "proxmox_virtual_environment_nodes" "all" {}

locals {
  pve_nodes        = toset(data.proxmox_virtual_environment_nodes.all.names)
  local_datastore  = "local-lvm"
  template_node    = "pve-3"
  shared_datastore = "cephy"
  shared_fs        = "cephfs"

  home_bridge    = "home"
  cluster_bridge = "cluster"

  # online_nodes = [
  #   for i, name in data.proxmox_virtual_environment_nodes.all.names :
  #   name if data.proxmox_virtual_environment_nodes.all.online[i]
  # ]

  ci_vendor_data = "${proxmox_virtual_environment_file.cloud_vendor_config.datastore_id}:${proxmox_virtual_environment_file.cloud_vendor_config.content_type}/${proxmox_virtual_environment_file.cloud_vendor_config.file_name}"

  user_account = {
    username = data.sops_file.secrets.data["ci.username"]
    password = data.sops_file.secrets.data["ci.password"]
    keys     = yamldecode(data.sops_file.secrets.raw)["ci"]["keys"] # sops provider can't read arrays for some reason - parse it manually
  }
  ignition_file_id = "cephfs:iso/ansible_ignition.iso"

  talos_schematic = "b56a539b12ecc6c822bb4cc7d53eae1db898799815705aa278dab74f38404b47"
}

# Create a custom cloud-init config using BPG provider
resource "proxmox_virtual_environment_file" "cloud_vendor_config" {
  node_name    = local.template_node
  datastore_id = local.shared_fs
  content_type = "snippets"

  source_raw {
    file_name = "vendor-data.yaml"
    data      = <<-EOF
      #cloud-config
      packages:
        - qemu-guest-agent
      # package_update: false  # Better to create quickly and upgrade later.  Also, specify in UI directly
      runcmd:
        - systemctl enable --now qemu-guest-agent
      EOF
  }
}

module "ubuntu_template" {
  source = "./modules/proxmox/shared_template"

  for_each = {
    focal = {
      year         = 20
      release_date = "20250624"
      checksum     = "18f2977d77dfea1b74aee14533bd21c34f789139e949c57023b7364894b7e5e9"
    }
    jammy = {
      year         = 22
      release_date = "20260826"
      checksum     = "c0a5af17e6c0f76351fe07e2fffef3011dab1facb8a8ed5701dcf648dabd4f0a"
    }
    noble = {
      year         = 24
      release_date = "20260826"
      checksum     = "d0fe84bb5f80853425fa6be28e2c106f30104c3cfe8611933f2e65c9b63f0e30"
    }
    resolute = {
      year         = 26
      release_date = "20260823"
      checksum     = "8196be9d7958059cb56c6c75c80fdf6cee8a8885bc149ea791d7db1c7ef93035"
    }
  }

  # VM Template Variables
  vm_id       = tonumber("${each.value.year}04")
  name        = "ubuntu-${each.value.year}-LTS-${each.key}"
  description = "Ubuntu LTS (${each.value.year}.04 ${each.key})"
  tags        = ["ubuntu"]

  vendor_data_file_id = local.ci_vendor_data
  user_account        = local.user_account

  # Image Variables
  url       = "https://cloud-images.ubuntu.com/releases/${each.value.year}.04/release-${each.value.release_date}/ubuntu-${each.value.year}.04-server-cloudimg-amd64.img"
  file_name = "ubuntu-${each.value.year}.04-server-cloudimg-amd64.qcow2"
  # Ubuntu uses the 'wrong' extension and we need to rename it to show in the right place for proxmox
  checksum = each.value.checksum
}

module "microos_template" {
  source = "./modules/proxmox/shared_template"

  # Image Variables
  url = "https://download.opensuse.org/tumbleweed/appliances/openSUSE-MicroOS.x86_64-kvm-and-xen.qcow2"

  # Template vars
  vm_id       = 5000
  name        = "microos"
  description = "OpenSUSE MicroOS"
  tags        = ["microos", "sle"]

  cdrom_file_id  = local.ignition_file_id
  initialization = false
}

module "debian_template" {
  source = "./modules/proxmox/shared_template"

  for_each = {
    bookworm = {
      v            = 12
      release_iden = "20260909-2596"
      checksum     = "e95cf7e6fcd8cf9c1bc525cfaa265b9dfc54af5abe07c98186cd533925f228b2b7f9eaec2f650a1923ae9ab56cf09869fe2d17c74037ce8285d955e38365d7ae"
    }
    trixie = {
      v            = 13
      release_iden = "20260831-2587"
      checksum     = "e4f716b1fb48be24085c0907bd1a0a31f03b7bf2adfbd46d9f39595a225dc38741a4b5d79910e61fa1d885ac043e5ea0663fe805f26944e1dc1211a3206022c2"
    }
  }

  # Image Variables
  url = "https://cloud.debian.org/images/cloud/${each.key}/${each.value.release_iden}/debian-${each.value.v}-nocloud-amd64-${each.value.release_iden}.qcow2"
  # Ubuntu uses the 'wrong' extension and we need to rename it to show in the right place for proxmox
  checksum           = each.value.checksum
  checksum_algorithm = "sha512"

  # VM Template Variables
  vm_id       = tonumber("${each.value.v}00")
  name        = "debian-${each.value.v}-${each.key}"
  description = "Debian ${each.value.v} ${each.key}"
  tags        = ["debian"]

  vendor_data_file_id = local.ci_vendor_data
  user_account        = local.user_account
}

# module "sle_leap" {
#   source = "./modules/proxmox/shared_template"
#
#   for_each = {
#     16 = {
#       point    = 1
#       checksum = "79deb563e392fb7ba86ca9e844b90a1a73846ce468d2c44b81d2f583b2ebb76b"
#     }
#   }
#
#   # Image Variables
#   url      = "https://download.opensuse.org/distribution/leap/${each.key}.${each.value.point}/appliances/Leap-${each.key}.${each.value.point}-Minimal-VM.x86_64-Cloud-Build2.${each.key}.qcow2"
#   checksum = each.value.checksum
#
#   # Template vars
#   vm_id               = tonumber(join("", [each.key, format("%02d", each.value.point), "0"]))
#   name                = "opensuse-leap-${each.key}"
#   description         = "OpenSUSE LEAP ${each.key}.${each.value.point}"
#   tags                = ["leap", "sle"]
#   vendor_data_file_id = local.ci_vendor_data
#   user_account        = local.user_account
# }

# resource "proxmox_cloned_vm" "samba-ad-dc" {
#   name      = "dc1"
#   node_name = "pve-3"
#   clone = {
#     source_vm_id     = module.ubuntu_templates["noble"].id
#     source_node_name = module.ubuntu_templates["noble"].node_name
#   }
# }

module "uk3s" {
  source    = "./modules/proxmox/vm_from_image"
  for_each  = local.pve_nodes
  node_name = each.key
  name      = join("-", ["uk3s", trimprefix(each.key, "pve-")])

  tags = ["k8s", "microos"]

  import_from  = module.microos_template.img.id
  datastore_id = local.local_datastore

  cpu_type        = "host"
  cpu_cores       = 8
  memory          = 8192
  memory_floating = null # badness with k3s?

  boot_disk = {
    size = 64
  }

  cdrom_file_id = local.ignition_file_id
  network_devices = [{
    bridge = local.cluster_bridge
  }]
  initialization = false

  additional_disks = {
    scsi1 = {
      # local path provisioner
      size = 4,
    },
    scsi2 = {
      # Longhorn
      size = 4
    }
  }
}

module "komodo" {
  source    = "./modules/proxmox/vm_from_image"
  node_name = local.template_node
  name      = "komodo"

  tags = ["docker", "docker-data", "ubuntu"]

  import_from  = module.ubuntu_template["noble"].img.id
  datastore_id = local.shared_datastore

  # Docker's data directory (/var/lib/docker), moved onto it by ansible/roles/docker_data_disk. The VM owns this disk:
  # replacing or deleting the VM deletes it, so move it off first (AGENTS.md, NOTES.md).
  additional_disks = {
    scsi1 = { size = 64, serial = "docker-data" }
  }

  cpu_cores       = 4
  memory          = 4096
  memory_floating = 2048

  vendor_data_file_id = local.ci_vendor_data
  user_account        = local.user_account
  ha                  = true

  network_devices = [{ bridge = local.cluster_bridge }]
}

module "docker" {
  source    = "./modules/proxmox/vm_from_image"
  node_name = local.template_node
  name      = "docker"

  tags = ["docker-data", "komodo-agent", "ubuntu"]

  import_from  = module.ubuntu_template["resolute"].img.id
  datastore_id = local.shared_datastore

  # Docker's data directory (/var/lib/docker), moved onto it by ansible/roles/docker_data_disk. The VM owns this disk:
  # replacing or deleting the VM deletes it, so move it off first (AGENTS.md, NOTES.md).
  additional_disks = {
    scsi1 = { size = 64, serial = "docker-data" }
  }

  cpu_cores       = 4
  memory          = 4096
  memory_floating = 2048

  vendor_data_file_id = local.ci_vendor_data
  user_account        = local.user_account
  ha                  = true

  network_devices = [{ bridge = local.cluster_bridge }]
}
# Import would destroy to recreate - wait until later
# module "nextcloud-aio" {
#   source    = "./modules/proxmox/vm_from_image"
#   node_name = local.template_node
#   name      = "nextcloud-aio"
#
#   tags = ["debian", "komodo-agent"]
#
#   import_from  = module.debian_template["trixie"].img.id
#   datastore_id = local.shared_datastore
#
#   # Docker's data directory (/var/lib/docker), moved onto it by ansible/roles/docker_data_disk. The VM owns this disk:
#   # replacing or deleting the VM deletes it, so move it off first (AGENTS.md, NOTES.md).
#   additional_disks = {
#     scsi1 = { size = 64, serial = "docker-data" }
#   }
#
#   cpu_sockets = 2
#   cpu_cores   = 4
#   memory      = 16384
#
#   vendor_data_file_id = local.ci_vendor_data
#   user_account        = local.user_account
#   ha                  = true
#
#   network_devices = [{ bridge = local.home_bridge }, { bridge = local.cluster_bridge }]
# }

# HA
resource "proxmox_harule" "racks_v3" {
  rule    = "racks_v3"
  type    = "node-affinity"
  comment = "Run VM's on x86-64v3 and above"
  resources = [
    module.komodo.ha_resource_id,
    module.docker.ha_resource_id,
  ]

  nodes = {
    pve-2 = null
    pve-3 = null
  }

  strict = true
}

# Datacenter options (datacenter.cfg). The resource owns the whole file: an option set in the UI but not here shows up
# in the plan as one to remove, so copy it here instead.
resource "proxmox_cluster_options" "options" {
  # On a node reboot or shutdown, live-migrate its HA resources away (as HA maintenance mode does) instead of the
  # default 'conditional', which stops them on a reboot and starts them again once the node is back. The Ansible
  # update_all playbook also uses maintenance mode explicitly; this covers reboots made any other way.
  ha_shutdown_policy = "migrate"
}

# TODO: remove once the options above are applied; the datacenter options always exist, so Terraform must adopt them.
import {
  to = proxmox_cluster_options.options
  id = "cluster"
}

resource "proxmox_download_file" "talos_img" {
  datastore_id = local.shared_fs
  content_type = "import"
  node_name    = local.template_node
  # qcow2 images are not explicitly listed in documentation, but apparently are available
  url       = "https://factory.talos.dev/image/${local.talos_schematic}/v1.13.9/metal-amd64-secureboot.qcow2"
  file_name = "talos-v1.13.9-metal-amd64-secureboot.qcow2"
}

# terraform import 'module.talos_cp["pve-2"].proxmox_virtual_environment_vm.vm' pve-2/109
module "talos_cp" {
  source  = "./modules/proxmox/vm_from_image"
  migrate = false
  for_each = {
    pve-1 = {},
    pve-2 = {},
    pve-3 = {},
  }
  node_name = each.key
  name      = join("", ["talos-", "c", trimprefix(each.key, "pve-")])

  tags = ["talos"]

  import_from  = proxmox_download_file.talos_img.id
  datastore_id = local.local_datastore

  cpu_cores       = 4
  memory          = 4096
  memory_floating = null
  cpu_type        = "host"

  # TODO: WARN: iothread is only valid with virtio disk or virtio-scsi-single controller, ignoring
  scsi_hardware = "virtio-scsi-pci"
  network_devices = [
    { bridge = local.cluster_bridge },
  ]
  initialization    = false
  pre_enrolled_keys = false # Required for talos to enroll own secure boot keys
}

# terraform import 'module.talos_worker["pve-3"].proxmox_virtual_environment_vm.vm' pve-3/112
module "talos_worker" {
  source  = "./modules/proxmox/vm_from_image"
  migrate = false
  for_each = {
    pve-1 = { mac_address = "BC:24:11:2A:38:98" },
    pve-2 = { mac_address = "bc:24:11:f6:d0:d5" },
    pve-3 = { mac_address = "BC:24:11:88:E4:96" },
  }
  node_name = each.key
  name      = join("", ["talos-", "w", trimprefix(each.key, "pve-")])

  tags = ["talos"]

  import_from  = proxmox_download_file.talos_img.id
  datastore_id = local.local_datastore

  cpu_cores       = 12
  memory          = 32764
  memory_floating = null
  cpu_type        = "host"

  # TODO: WARN: iothread is only valid with virtio disk or virtio-scsi-single controller, ignoring
  scsi_hardware = "virtio-scsi-pci"
  network_devices = [
    {
      bridge      = local.cluster_bridge,
      mac_address = each.value.mac_address,
    },
  ]
  boot_disk = {
    size   = 64
    backup = false
  }
  additional_disks = {
    scsi1 = {
      size   = 192
      backup = false
    }
  }
  initialization    = false
  pre_enrolled_keys = false # Required for talos to enroll own secure boot keys
}

# module "omni" {
#   source    = "./modules/proxmox/vm_from_image"
#   node_name = local.template_node
#   name      = "omni"
#
#   tags = ["ubuntu"]
#
#   import_from  = module.ubuntu_template["resolute"].img.id
#   datastore_id = local.shared_datastore
#   description  = "Omni control plane for Talos"
#
#   cpu_cores       = 4
#   memory          = 8192
#   memory_floating = 4096
#
#   vendor_data_file_id = local.ci_vendor_data
#   user_account        = local.user_account
#   ha                  = true
#
#   additional_disks = {
#     scsi10 = {
#       size = 128
#     }
#   }
#
#   network_devices = [
#     { bridge = local.cluster_bridge }
#   ]
# }
