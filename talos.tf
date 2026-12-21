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

# The mgmt cluster: one Talos VM under Proxmox HA that runs Omni (talos/mgmt/README.md, clusters/mgmt).
module "talos_mgmt" {
  source       = "./modules/talos_single_node"
  cluster_name = "mgmt"
  secrets_file = "talos/mgmt/secrets.enc.yaml" # created once with talosctl gen secrets (talos/mgmt/README.md)
  schematic    = file("talos/schematics/proxmox_vm.yaml")

  talos_version      = "v1.14.8"
  config_contract    = "v1.14"
  kubernetes_version = "v1.36.7"

  # Cluster Public; the node's address is 10.10.10.<VM ID> (terraform output talos_mgmt_ip).
  network = { cidr = "10.10.10.0/24", gateway = "10.10.10.1" }

  vm = {
    name          = "talos-mgmt"
    node_name     = local.template_node
    datastore_id  = local.shared_datastore
    image_store   = local.shared_fs
    bridge        = local.cluster_bridge
    cpu_cores     = 4
    memory        = 8192
    boot_disk_gib = 64
    description   = "Talos mgmt cluster (Omni)"
  }

  config_patches = [
    file("talos/patches/global/machine-kubelet.yaml"),
    file("talos/patches/global/machine-network.yaml"),
    file("talos/patches/controller/cluster.yaml"),
    file("talos/mgmt/patch.yaml"),
  ]
}

output "talos_mgmt_ip" {
  description = "The mgmt node's address: MGMT_NODE_IP in clusters/mgmt, and the target of omni.<domain>."
  value       = module.talos_mgmt.ip
}
