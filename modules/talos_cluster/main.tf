# A Talos cluster on nodes that already run Talos (VMs from modules/proxmox/talos_vm, or bare metal): their machine
# configs, OS upgrades, bootstrap and Kubernetes upgrades. It doesn't create machines.
#
# The cluster PKI never enters the Terraform state: it is a talosctl gen secrets bundle in SOPS, read ephemerally and
# passed to write-only arguments (Terraform >= 1.11). talosconfig and kubeconfig are derived from the bundle when needed.

terraform {
  required_providers {
    sops = {
      source = "carlpett/sops"
    }
    talos = {
      source = "siderolabs/talos"
    }
  }
}

ephemeral "sops_file" "secrets" {
  source_file = var.secrets_file
  input_type  = "yaml"
}

locals {
  controlplanes = [for name, node in var.nodes : node.ip if node.controlplane]

  # talosctl's secrets bundle uses its own key names; the provider wants these.
  bundle = yamldecode(ephemeral.sops_file.secrets.raw)
  machine_secrets = {
    cluster    = local.bundle.cluster
    trustdinfo = local.bundle.trustdinfo
    secrets = {
      bootstrap_token             = local.bundle.secrets.bootstraptoken
      secretbox_encryption_secret = local.bundle.secrets.secretboxencryptionsecret
    }
    certs = {
      etcd               = { cert = local.bundle.certs.etcd.crt, key = local.bundle.certs.etcd.key }
      k8s                = { cert = local.bundle.certs.k8s.crt, key = local.bundle.certs.k8s.key }
      k8s_aggregator     = { cert = local.bundle.certs.k8saggregator.crt, key = local.bundle.certs.k8saggregator.key }
      k8s_serviceaccount = { key = local.bundle.certs.k8sserviceaccount.key }
      os                 = { cert = local.bundle.certs.os.crt, key = local.bundle.certs.os.key }
    }
  }
}

ephemeral "talos_machine_configuration" "nodes" {
  for_each = var.nodes

  cluster_name       = var.cluster_name
  cluster_endpoint   = var.endpoint
  machine_type       = each.value.controlplane ? "controlplane" : "worker"
  machine_secrets    = local.machine_secrets
  talos_version      = var.config_contract
  kubernetes_version = var.kubernetes_version
  # Talos defaults, plus the hostname and whatever the caller adds.
  config_patches = concat(
    [yamlencode({ machine = { network = { hostname = each.key } } })],
    var.patches,
    each.value.patches,
  )
}

ephemeral "talos_client_configuration" "this" {
  cluster_name    = var.cluster_name
  machine_secrets = local.machine_secrets
  endpoints       = local.controlplanes
}

resource "talos_machine" "nodes" {
  for_each = var.nodes

  node                     = each.value.ip
  client_configuration_wo  = ephemeral.talos_client_configuration.this.client_configuration
  machine_configuration_wo = ephemeral.talos_machine_configuration.nodes[each.key].machine_configuration
  # The node's installer (its schematic) at the cluster's Talos version: changing either upgrades the node in place.
  # TODO: drain and order upgrades (drain_on_upgrade, kubeconfig_wo) once a cluster has more than one node.
  image = "${each.value.installer}:${var.talos_version}"
  # Kubernetes versions belong to talos_cluster.
  ignore_kubernetes_upgrade_drift = true
}

resource "talos_cluster" "this" {
  depends_on = [talos_machine.nodes]

  node                    = local.controlplanes[0]
  control_plane_nodes     = local.controlplanes
  client_configuration_wo = ephemeral.talos_client_configuration.this.client_configuration
  kubernetes_version      = var.kubernetes_version
}
