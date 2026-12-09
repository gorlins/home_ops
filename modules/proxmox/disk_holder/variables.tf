variable "node_name" {
  description = "Proxmox node the holder VM is defined on. It never runs, so this only says where its config lives."
  type        = string
}

variable "vm_id" {
  description = "ID for the holder VM. Its disks are named after it (vm-<id>-disk-<n>)."
  type        = number
  default     = null
}

variable "name" {
  description = "Holder VM name, e.g. `<vm>-data`."
  type        = string
}

variable "description" {
  description = "Holder VM description."
  type        = string
  default     = null
}

variable "tags" {
  description = "Extra Proxmox tags; `data` is always added."
  type        = list(string)
  default     = []
}

variable "datastore_id" {
  description = "Datastore for the disks. Use shared storage (Ceph RBD) so any node can attach them."
  type        = string
  default     = "cephy"
}

variable "disks" {
  description = "Disks keyed by interface on the holder (scsi0, scsi1, ...), with size in GiB."
  type = map(object({
    size   = number
    backup = optional(bool, true)
  }))
}
