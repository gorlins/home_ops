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

output "installer_image" {
  description = "Installer for this VM's schematic and talos_version, for talos_cluster's nodes."
  value       = data.talos_image_factory_urls.this.urls.installer_secureboot
}

output "ha_resource_id" {
  value = module.vm.ha_resource_id
}
