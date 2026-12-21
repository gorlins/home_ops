# A single-node Talos cluster (control plane that also runs workloads) in a Proxmox HA VM.
# Terraform owns the VM and the node's Talos config, OS upgrades and Kubernetes upgrades. The cluster PKI never enters
# the Terraform state: it is read from SOPS ephemerally and passed to write-only arguments (Terraform >= 1.11).

terraform {
  required_providers {
    proxmox = {
      source = "bpg/proxmox"
    }
    sops = {
      source = "carlpett/sops"
    }
    talos = {
      source = "siderolabs/talos"
    }
  }
}

# The VM ID is the lowest free one at creation, Proxmox's own rule, chosen here rather than by Proxmox because the
# address derives from it and has to be on the cloud-init drive of the same VM. It's kept once chosen.
data "proxmox_virtual_environment_vms" "all" {}

resource "terraform_data" "vm_id" {
  input = min(setsubtract(range(100, 255), data.proxmox_virtual_environment_vms.all.vms[*].vm_id)...)

  lifecycle {
    ignore_changes = [input]
  }
}

locals {
  vm_id    = terraform_data.vm_id.output
  ip       = cidrhost(var.network.cidr, local.vm_id)
  endpoint = "https://${local.ip}:6443"

  # talosctl's secrets bundle uses its own key names; the provider wants these.
  bundle = yamldecode(ephemeral.sops_file.secrets.raw)
  machine_secrets = {
    cluster    = local.bundle.cluster
    trustdinfo = local.bundle.trustdinfo
    secrets = {
      bootstrap_token             = local.bundle.secrets.bootstraptoken
      secretbox_encryption_secret = local.bundle.secrets.secretboxencryptionsecret
    }
    certs = {
      etcd               = { cert = local.bundle.certs.etcd.crt, key = local.bundle.certs.etcd.key }
      k8s                = { cert = local.bundle.certs.k8s.crt, key = local.bundle.certs.k8s.key }
      k8s_aggregator     = { cert = local.bundle.certs.k8saggregator.crt, key = local.bundle.certs.k8saggregator.key }
      k8s_serviceaccount = { key = local.bundle.certs.k8sserviceaccount.key }
      os                 = { cert = local.bundle.certs.os.crt, key = local.bundle.certs.os.key }
    }
  }
}

ephemeral "sops_file" "secrets" {
  source_file = var.secrets_file
  input_type  = "yaml"
}

resource "talos_image_factory_schematic" "this" {
  schematic = var.schematic
}

data "talos_image_factory_urls" "this" {
  schematic_id  = talos_image_factory_schematic.this.id
  talos_version = var.talos_version
  # nocloud reads its network config from the Proxmox cloud-init drive, also in maintenance mode.
  platform          = "nocloud"
  disk_image_format = "qcow2"
}

# Only the first boot uses this image; later versions arrive through talos_machine's installer image.
resource "proxmox_download_file" "image" {
  datastore_id = var.vm.image_store
  content_type = "import"
  node_name    = var.vm.node_name
  url          = data.talos_image_factory_urls.this.urls.disk_image_secureboot
  file_name    = "talos-${var.talos_version}-${substr(talos_image_factory_schematic.this.id, 0, 8)}-nocloud-amd64-secureboot.qcow2"

  lifecycle {
    # A newer image must not replace the VM it was imported into.
    ignore_changes = [url, file_name]
  }
}

module "vm" {
  source      = "../proxmox/vm_from_image"
  node_name   = var.vm.node_name
  name        = var.vm.name
  vm_id       = local.vm_id
  description = var.vm.description
  tags        = ["talos"]

  import_from  = proxmox_download_file.image.id
  datastore_id = var.vm.datastore_id
  ha           = true

  cpu_cores       = var.vm.cpu_cores
  memory          = var.vm.memory
  memory_floating = null
  boot_disk       = { size = var.vm.boot_disk_gib }

  network_devices = [{
    bridge  = var.vm.bridge
    address = "${local.ip}/${split("/", var.network.cidr)[1]}"
    gateway = var.network.gateway
  }]
  initialization    = true
  pre_enrolled_keys = false # Talos enrolls its own Secure Boot keys
}

ephemeral "talos_machine_configuration" "this" {
  cluster_name       = var.cluster_name
  cluster_endpoint   = local.endpoint
  machine_type       = "controlplane"
  machine_secrets    = local.machine_secrets
  talos_version      = var.config_contract
  kubernetes_version = var.kubernetes_version
  # Talos defaults otherwise: only what a single node needs, plus any patches the caller adds.
  config_patches = concat([
    yamlencode({
      cluster = { allowSchedulingOnControlPlanes = true }
      machine = { network = { hostname = var.vm.name } }
    }),
  ], var.config_patches)
}

ephemeral "talos_client_configuration" "this" {
  cluster_name    = var.cluster_name
  machine_secrets = local.machine_secrets
  endpoints       = [local.ip]
  nodes           = [local.ip]
}

resource "talos_machine" "this" {
  depends_on = [module.vm]

  node                     = local.ip
  client_configuration_wo  = ephemeral.talos_client_configuration.this.client_configuration
  machine_configuration_wo = ephemeral.talos_machine_configuration.this.machine_configuration
  # Changing talos_version upgrades the node in place.
  image = data.talos_image_factory_urls.this.urls.installer_secureboot
  # Kubernetes versions belong to talos_cluster.
  ignore_kubernetes_upgrade_drift = true
}

resource "talos_cluster" "this" {
  depends_on = [talos_machine.this]

  node                    = local.ip
  client_configuration_wo = ephemeral.talos_client_configuration.this.client_configuration
  kubernetes_version      = var.kubernetes_version
}
