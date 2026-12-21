output "ha_resource_id" {
  value = module.vm.ha_resource_id
}

output "vm_id" {
  value = local.vm_id
}

output "ip" {
  description = "The node's address, derived from its VM ID. Downstream config (MGMT_NODE_IP, DNS) reads it from here."
  value       = local.ip
}
