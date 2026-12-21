#
# resource "talos_image_factory_schematic" "this" {
#   for_each  = toset(["proxmox_vm", "opti"])
#   schematic = file("./talos/schematics/${each.value}.yaml")
# }
#
# # terraform import 'module.talos.talos_machine.nodes["10.10.10.X"]' 10.10.10.X
# module "talos" {
#   source       = "./modules/talos_cluster"
#   cluster_name = "kubernetes"
#   vip          = "10.10.10.8"
#
#   schematic_id = talos_image_factory_schematic.this["proxmox_vm"].id
#
#   global_patches = [
#     file("./talos/patches/global/cilium.yaml"),
#     file("./talos/patches/global/cluster.yaml"),
#     file("./talos/patches/global/machine-files.yaml"),
#     file("./talos/patches/global/machine-kernel.yaml"),
#     file("./talos/patches/global/machine-kubelet.yaml"),
#     file("./talos/patches/global/machine-network.yaml"),
#   ]
#   controlplane_patches = [
#     file("./talos/patches/controller/cluster.yaml")
#   ]
#   worker_patches = [
#     file("./talos/patches/worker/machine-kubelet.yaml")
#   ]
#
#   nodes = {
#     "10.10.10.106" = {
#       hostname     = "talos-c1"
#       controlplane = true
#     }
#   }
# }
#
# output "kubeconfig" {
#   value     = module.talos.kubeconfig
#   sensitive = true
# }
#
# output "talosconfig" {
#   value     = module.talos.talosconfig
#   sensitive = true
# }
# # data "talos_client_configuration" "this" {
# #   cluster_name         = var.cluster_name
# #   client_configuration = talos_machine_secrets.this.client_configuration
# #   endpoints            = [for k, v in var.node_data.controlplanes : k]
# # }
# #
# # resource "talos_machine_configuration_apply" "controlplane" {
# #   client_configuration        = talos_machine_secrets.this.client_configuration
# #   machine_configuration_input = data.talos_machine_configuration.controlplane.machine_configuration
# #   for_each                    = var.node_data.controlplanes
# #   node                        = each.key
# #   config_patches = [
# #     templatefile("./templates/install-disk-and-hostname.yaml.tmpl", {
# #       hostname     = each.value.hostname == null ? format("%s-cp-%s", var.cluster_name, index(keys(var.node_data.controlplanes), each.key)) : each.value.hostname
# #       install_disk = each.value.install_disk
# #     }),
# #     file("./files/cp-scheduling.yaml"),
# #   ]
# # }
# #
# # resource "talos_machine_configuration_apply" "worker" {
# #   client_configuration        = talos_machine_secrets.this.client_configuration
# #   machine_configuration_input = data.talos_machine_configuration.worker.machine_configuration
# #   for_each                    = var.node_data.workers
# #   node                        = each.key
# #   config_patches = [
# #     templatefile("./templates/install-disk-and-hostname.yaml", {
# #       hostname     = each.value.hostname == null ? format("%s-worker-%s", var.cluster_name, index(keys(var.node_data.workers), each.key)) : each.value.hostname
# #       install_disk = each.value.install_disk
# #     })
# #   ]
# # }
# #
# # resource "talos_machine_bootstrap" "this" {
# #   depends_on = [talos_machine_configuration_apply.controlplane]
# #
# #   client_configuration = talos_machine_secrets.this.client_configuration
# #   node                 = [for k, v in var.node_data.controlplanes : k][0]
# # }
# #
# # resource "talos_cluster_kubeconfig" "this" {
# #   depends_on           = [talos_machine_bootstrap.this]
# #   client_configuration = talos_machine_secrets.this.client_configuration
# #   node                 = [for k, v in var.node_data.controlplanes : k][0]
# # }

# The mgmt cluster: one Talos VM under Proxmox HA that runs Omni (clusters/mgmt/talos/README.md, clusters/mgmt).
locals {
  # The mgmt cluster's Talos version: talos_mgmt upgrades the node to it. The VM boots it only at creation.
  talos_mgmt_version = "v1.14.8"
}

module "talos_mgmt_vm" {
  source      = "./modules/proxmox/talos_vm"
  name        = "talos-mgmt"
  description = "Talos mgmt cluster (Omni)"

  node_name    = local.template_node
  datastore_id = local.shared_datastore # on Ceph, so Proxmox HA can restart it on any node
  image_store  = local.shared_fs
  ha           = true

  cpu_cores     = 4
  memory        = 8192
  boot_disk_gib = 32
  # Omni's state (clusters/mgmt/omni/omni/volume.yaml), apart from Talos's own disk so a reset or reinstall keeps it.
  additional_disks = { scsi1 = { size = 32, serial = "omni-data" } }

  # The address is 10.10.10.<VM ID> (terraform output talos_mgmt_ip).
  networks = [{ bridge = local.cluster_bridge, cidr = "10.10.10.0/24", gateway = "10.10.10.1" }]

  talos_version = local.talos_mgmt_version # first boot only
  # Only the Proxmox guest agent. Prod's storage extensions (iscsi-tools, util-linux-tools) serve Longhorn, which mgmt
  # doesn't run: its one volume is a static local one.
  schematic = yamlencode({
    customization = { systemExtensions = { officialExtensions = ["siderolabs/qemu-guest-agent"] } }
  })
}

module "talos_mgmt" {
  source       = "./modules/talos_cluster"
  cluster_name = "mgmt"
  endpoint     = "https://${module.talos_mgmt_vm.ip}:6443"
  secrets_file = "clusters/mgmt/talos/secrets.enc.yaml" # created once with talosctl gen secrets (clusters/mgmt/talos/README.md)

  talos_version      = local.talos_mgmt_version
  config_contract    = "v1.14"
  kubernetes_version = "v1.36.7"

  nodes = {
    talos-mgmt = {
      ip           = module.talos_mgmt_vm.ip
      controlplane = true
      installer    = module.talos_mgmt_vm.installer
      # The data disk above, mounted at /var/mnt/omni.
      patches = [yamlencode({
        apiVersion   = "v1alpha1"
        kind         = "UserVolumeConfig"
        name         = "omni"
        provisioning = { diskSelector = { match = "disk.serial == \"omni-data\"" }, grow = true }
        filesystem   = { type = "xfs" }
      })]
    }
  }
  # One node: it is the control plane and runs the workloads. Talos defaults otherwise.
  patches = [yamlencode({ cluster = { allowSchedulingOnControlPlanes = true } })]
}

output "talos_mgmt_ip" {
  description = "The mgmt node's address: MGMT_NODE_IP in clusters/mgmt, and the target of omni.<domain>."
  value       = module.talos_mgmt_vm.ip
}
