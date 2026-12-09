terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.53.1"
    }
  }
}

# A VM that only owns data disks. It has no OS and is never started. Another VM attaches its disks, so that VM
# can be destroyed and rebuilt without losing them. This is the "Attached disks" pattern from the bpg/proxmox docs
# (proxmox_virtual_environment_vm, marked experimental there). Never attach a disk to two running VMs.
resource "proxmox_virtual_environment_vm" "holder" {
  node_name   = var.node_name
  vm_id       = var.vm_id
  name        = var.name
  description = var.description
  tags        = concat(["data"], var.tags)

  started    = false
  on_boot    = false
  protection = true # Proxmox refuses to delete it, or its disks, until this is turned off

  dynamic "disk" {
    for_each = var.disks
    iterator = disk
    content {
      datastore_id = var.datastore_id
      interface    = disk.key
      size         = disk.value.size
      file_format  = "raw"
      ssd          = true
      discard      = "on"
      backup       = disk.value.backup
    }
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [node_name]
  }
}
