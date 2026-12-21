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
  }
  # State is in a versioned bucket on the Proxmox cluster's Ceph RGW, locked with S3 conditional writes
  # (knowledge/hardware/terraform-state.md). `scripts/terraform/backup-state.sh` keeps an encrypted off-site copy.
  #
  # The endpoint and keys come from the `home-ops-tfstate` profile in ~/.aws/config and ~/.aws/credentials, so the
  # domain stays out of this public repo and the profile doesn't clash with the AWS provider's own AWS_PROFILE.
  backend "s3" {
    profile      = "home-ops-tfstate"
    bucket       = "tfstate"
    key          = "home-ops/terraform.tfstate"
    region       = "us-east-1" # RGW ignores it, but the SDK needs one
    use_lockfile = true
    # RGW is S3-compatible but isn't AWS: no virtual-hosted buckets, STS, account id or EC2 metadata.
    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
  }
}

provider "sops" {}
