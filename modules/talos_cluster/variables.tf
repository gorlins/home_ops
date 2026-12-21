variable "cluster_name" {
  type = string
}

variable "endpoint" {
  description = "Kubernetes API URL, e.g. https://<control plane or VIP>:6443."
  type        = string
}

variable "secrets_file" {
  description = "SOPS-encrypted talosctl gen secrets bundle: the cluster's PKI. Never regenerate it for a running cluster."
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

variable "nodes" {
  description = "Nodes by hostname."
  type = map(object({
    ip           = string
    controlplane = bool
    installer    = string # installer image without its tag, e.g. factory.talos.dev/nocloud-installer-secureboot/<schematic>
    patches      = optional(list(string), [])
  }))
}

variable "talos_version" {
  description = "Talos version of every node (the installer tag). Changing it upgrades the nodes in place."
  type        = string
}

variable "patches" {
  description = "Config patches for every node, on top of Talos's defaults."
  type        = list(string)
  default     = []
}
