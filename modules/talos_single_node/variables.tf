variable "cluster_name" {
  type = string
}

variable "secrets_file" {
  description = "SOPS-encrypted talosctl gen secrets bundle: the cluster's PKI, read ephemerally so it never enters the state."
  type        = string
}

variable "talos_version" {
  description = "Installed Talos version; changing it upgrades the node."
  type        = string
}

variable "config_contract" {
  description = "Talos config contract: keep it at the version the cluster was created with (bumping it regenerates the config)."
  type        = string
}

variable "kubernetes_version" {
  description = "Installed Kubernetes version; changing it runs Talos's upgrade-k8s."
  type        = string
}

variable "schematic" {
  description = "Image Factory schematic YAML."
  type        = string
}

variable "config_patches" {
  type    = list(string)
  default = []
}

variable "network" {
  description = <<-EOT
    The node's subnet and gateway. Its address is the host number equal to its VM ID (knowledge/networking/lan.md),
    set through Proxmox cloud-init (nocloud) so Talos has it before its first config.
  EOT
  type = object({
    cidr    = string
    gateway = string
  })
}

variable "vm" {
  description = "The Proxmox VM: on a shared datastore, under Proxmox HA, so it can restart on any node."
  type = object({
    name          = string
    node_name     = string
    datastore_id  = string
    image_store   = string # file storage for the downloaded disk image
    bridge        = string
    cpu_cores     = number
    memory        = number
    boot_disk_gib = number
    description   = optional(string)
  })
}
