output "vm_id" {
  value = local.vm_id
}

output "ip" {
  description = "The first NIC's address: the node's address for Talos and Kubernetes."
  value       = local.ips[0]
}

output "ips" {
  description = "Each NIC's static address, null where it uses DHCP."
  value       = local.ips
}

output "installer" {
  description = "Installer image for this VM's schematic, without a tag: talos_cluster adds the cluster's Talos version."
  value       = trimsuffix(data.talos_image_factory_urls.this.urls.installer_secureboot, ":${var.talos_version}")
}

output "ha_resource_id" {
  value = module.vm.ha_resource_id
}
