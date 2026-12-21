# The mgmt cluster: one Talos VM under Proxmox HA that runs Omni (talos/mgmt/README.md, clusters/mgmt).
# Terraform owns the VM and the node's Talos config, OS upgrades and Kubernetes upgrades.
# The cluster PKI never enters the Terraform state: it is read from SOPS ephemerally and passed to write-only arguments.

locals {
  mgmt = {
    name  = "talos-mgmt"
    vm_id = 120
    # Matches the VM ID (knowledge/networking/lan.md). Talos gets it by DHCP: reserve it for the MAC in UniFi first.
    ip          = "10.10.10.120"
    mac_address = "BC:24:11:77:A5:0C"

    # The installed versions: changing either upgrades the cluster.
    talos_version      = "v1.14.8"
    kubernetes_version = "v1.36.7"
    # Talos's config contract: stays at the version the cluster was created with (bumping it regenerates the config).
    config_contract = "v1.14"
  }
  mgmt_endpoint = "https://${local.mgmt.ip}:6443"

  # talosctl's secrets bundle uses its own key names; the provider wants these.
  mgmt_bundle = yamldecode(ephemeral.sops_file.talos_mgmt.raw)
  mgmt_machine_secrets = {
    cluster    = local.mgmt_bundle.cluster
    trustdinfo = local.mgmt_bundle.trustdinfo
    secrets = {
      bootstrap_token             = local.mgmt_bundle.secrets.bootstraptoken
      secretbox_encryption_secret = local.mgmt_bundle.secrets.secretboxencryptionsecret
    }
    certs = {
      etcd               = { cert = local.mgmt_bundle.certs.etcd.crt, key = local.mgmt_bundle.certs.etcd.key }
      k8s                = { cert = local.mgmt_bundle.certs.k8s.crt, key = local.mgmt_bundle.certs.k8s.key }
      k8s_aggregator     = { cert = local.mgmt_bundle.certs.k8saggregator.crt, key = local.mgmt_bundle.certs.k8saggregator.key }
      k8s_serviceaccount = { key = local.mgmt_bundle.certs.k8sserviceaccount.key }
      os                 = { cert = local.mgmt_bundle.certs.os.crt, key = local.mgmt_bundle.certs.os.key }
    }
  }
}

ephemeral "sops_file" "talos_mgmt" {
  # Created once with talosctl gen secrets (talos/mgmt/README.md).
  source_file = "talos/mgmt/secrets.enc.yaml"
  input_type  = "yaml"
}

resource "talos_image_factory_schematic" "proxmox_vm" {
  schematic = file("talos/schematics/proxmox_vm.yaml")
}

data "talos_image_factory_urls" "mgmt" {
  schematic_id      = talos_image_factory_schematic.proxmox_vm.id
  talos_version     = local.mgmt.talos_version
  platform          = "metal"
  disk_image_format = "qcow2"
}

# Only the first boot uses this image; later versions arrive through talos_machine's installer image.
resource "proxmox_download_file" "talos_mgmt_img" {
  datastore_id = local.shared_fs
  content_type = "import"
  node_name    = local.template_node
  url          = data.talos_image_factory_urls.mgmt.urls.disk_image_secureboot
  file_name    = "talos-${local.mgmt.talos_version}-${substr(talos_image_factory_schematic.proxmox_vm.id, 0, 8)}-metal-amd64-secureboot.qcow2"

  lifecycle {
    # A newer image must not replace the VM it was imported into.
    ignore_changes = [url, file_name]
  }
}

module "talos_mgmt" {
  source    = "./modules/proxmox/vm_from_image"
  node_name = local.template_node
  name      = local.mgmt.name
  vm_id     = local.mgmt.vm_id

  tags        = ["talos"]
  description = "Talos mgmt cluster (Omni)"

  import_from = proxmox_download_file.talos_mgmt_img.id
  # On Ceph, so Proxmox HA can restart it on any node. Omni's state is a local volume on this disk.
  datastore_id = local.shared_datastore
  ha           = true

  cpu_cores       = 4
  memory          = 8192
  memory_floating = null

  boot_disk = {
    size = 64
  }

  network_devices = [
    { bridge = local.cluster_bridge, mac_address = local.mgmt.mac_address },
  ]
  initialization    = false
  pre_enrolled_keys = false # Talos enrolls its own Secure Boot keys
}

ephemeral "talos_machine_configuration" "mgmt" {
  cluster_name       = "mgmt"
  cluster_endpoint   = local.mgmt_endpoint
  machine_type       = "controlplane"
  machine_secrets    = local.mgmt_machine_secrets
  talos_version      = local.mgmt.config_contract
  kubernetes_version = local.mgmt.kubernetes_version
  docs               = false
  examples           = false
  config_patches = [
    file("talos/patches/global/cilium.yaml"),
    file("talos/patches/global/machine-kubelet.yaml"),
    file("talos/patches/global/machine-network.yaml"),
    file("talos/patches/controller/cluster.yaml"),
    file("talos/mgmt/patch.yaml"),
  ]
}

ephemeral "talos_client_configuration" "mgmt" {
  cluster_name    = "mgmt"
  machine_secrets = local.mgmt_machine_secrets
  endpoints       = [local.mgmt.ip]
  nodes           = [local.mgmt.ip]
}

resource "talos_machine" "mgmt" {
  depends_on = [module.talos_mgmt]

  node                     = local.mgmt.ip
  client_configuration_wo  = ephemeral.talos_client_configuration.mgmt.client_configuration
  machine_configuration_wo = ephemeral.talos_machine_configuration.mgmt.machine_configuration
  # Changing talos_version upgrades the node in place.
  image = data.talos_image_factory_urls.mgmt.urls.installer_secureboot
  # Kubernetes versions belong to talos_cluster.
  ignore_kubernetes_upgrade_drift = true
}

resource "talos_cluster" "mgmt" {
  depends_on = [talos_machine.mgmt]

  node                    = local.mgmt.ip
  client_configuration_wo = ephemeral.talos_client_configuration.mgmt.client_configuration
  kubernetes_version      = local.mgmt.kubernetes_version
}
