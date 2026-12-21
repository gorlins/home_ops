output "vm_id" {
  value = local.vm_id
}

output "ip" {
  value = local.ip
}

output "installer_image" {
  description = "Installer for this VM's schematic and talos_version, for talos_cluster's nodes."
  value       = data.talos_image_factory_urls.this.urls.installer_secureboot
}

output "ha_resource_id" {
  value = module.vm.ha_resource_id
}
