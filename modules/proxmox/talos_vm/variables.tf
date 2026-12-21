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

variable "network" {
  type = object({
    bridge  = string
    cidr    = string
    gateway = string
  })
}

variable "schematic" {
  description = "Image Factory schematic YAML."
  type        = string
}

variable "talos_version" {
  description = "Talos version of the first-boot image, and of the installer image in the outputs."
  type        = string
}
