terraform {
  required_version = ">= 1.15"
  required_providers {
    sops = {
      source  = "carlpett/sops"
      version = "~> 1.4"
    }
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.119"
    }
    ct = {
      # Butane to Ignition for Fedora CoreOS VMs (coreos.tf)
      source  = "poseidon/ct"
      version = "~> 0.14"
    }
    talos = {
      source  = "siderolabs/talos"
      version = "~> 0.12"
    }
    aws = {
      # External Secrets IAM (aws.tf)
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
    tailscale = {
      # Tailnet policy and DNS for remote access (tailscale.tf)
      source  = "tailscale/tailscale"
      version = "~> 0.30"
    }
  }
  cloud {
    organization = "soybagel"
    workspaces {
      name = "local"
    }
  }
}

provider "sops" {}
