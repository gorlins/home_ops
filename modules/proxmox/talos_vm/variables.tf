variable "name" {
  type = string
}

variable "description" {
  type    = string
  default = null
}

variable "vm_id" {
  description = "Leave null for the lowest free ID."
  type        = number
  default     = null
}

variable "node_name" {
  description = "The Proxmox node that downloads the image and first runs the VM."
  type        = string
}

variable "datastore_id" {
  type = string
}

variable "image_store" {
  description = "File storage for the downloaded disk image."
  type        = string
}

variable "ha" {
  type    = bool
  default = false
}

variable "cpu_cores" {
  type = number
}

variable "memory" {
  type = number
}

variable "boot_disk_gib" {
  type = number
}

variable "networks" {
  description = "NICs in order. With a cidr, a NIC's address is <VM ID> in that subnet; without one, DHCP. The first is the node's address (output ip), so it needs a cidr."
  type = list(object({
    bridge  = string
    vlan_id = optional(number)
    mtu     = optional(number)
    cidr    = optional(string)
    gateway = optional(string) # usually only on one NIC
  }))

  validation {
    condition     = length(var.networks) > 0 && var.networks[0].cidr != null
    error_message = "The first NIC needs a cidr: it's the node's address."
  }
}

variable "schematic" {
  description = "Image Factory schematic YAML."
  type        = string
}

variable "talos_version" {
  description = "Talos version of the first-boot image, and of the installer image in the outputs."
  type        = string
}
