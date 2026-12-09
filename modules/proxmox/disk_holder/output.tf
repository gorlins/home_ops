output "vm_id" {
  description = "Holder VM ID. Its disks are <datastore>:vm-<id>-disk-<n>, numbered in creation order."
  value       = proxmox_virtual_environment_vm.holder.vm_id
}
