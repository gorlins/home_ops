# AWS: SSM Parameter Store as the External Secrets backend for credentials that work from the internet
# (knowledge/gitops/secrets.md). Only IAM is managed here. Parameter values are entered in the AWS console
# (SecureString, default aws/ssm key), never in git or Terraform state.
#
# Credentials: the provider uses the admin's own AWS session (AWS_PROFILE / SSO). No AWS key is stored in this repo.
#
# Nothing here is secret, so nothing needs to be ephemeral: the IAM user, its policy and the account id are fine in state.
# Ephemeral resources only read values; none can create the access key, so it is made outside Terraform (see the bottom).
# If Terraform ever manages parameter values, use aws_ssm_parameter's write-only `value_wo` so they stay out of state.

locals {
  aws_region = "us-east-1" # keep in sync with the ClusterSecretStore (kubernetes/apps/external-secrets)

  # One read-only IAM user per cluster, each limited to its own parameter path, so one cluster's key can't read
  # another's secrets. Add "k3s" here when that cluster gets External Secrets.
  eso_clusters = {
    kubernetes = "/home-ops/kubernetes" # the Talos cluster
  }
}

provider "aws" {
  region = local.aws_region
  default_tags {
    tags = {
      managed-by = "terraform"
      repo       = "gorlins/home_ops"
    }
  }
}

data "aws_caller_identity" "current" {}

resource "aws_iam_user" "external_secrets" {
  for_each = local.eso_clusters
  name     = "home-ops-external-secrets-${each.key}"
  path     = "/home-ops/"
}

# Read-only, one path. The aws/ssm KMS key's own policy already lets account principals decrypt through SSM,
# so no kms:Decrypt grant is needed while parameters use the default key.
data "aws_iam_policy_document" "external_secrets" {
  for_each = local.eso_clusters
  statement {
    sid     = "ReadClusterParameters"
    actions = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath"]
    resources = [
      "arn:aws:ssm:${local.aws_region}:${data.aws_caller_identity.current.account_id}:parameter${each.value}",
      "arn:aws:ssm:${local.aws_region}:${data.aws_caller_identity.current.account_id}:parameter${each.value}/*",
    ]
  }
}

resource "aws_iam_user_policy" "external_secrets" {
  for_each = local.eso_clusters
  name     = "read-ssm-parameters"
  user     = aws_iam_user.external_secrets[each.key].name
  policy   = data.aws_iam_policy_document.external_secrets[each.key].json
}

# The access key is deliberately not a Terraform resource: its secret would land in state. NOTES.md,
# "Load the External Secrets AWS key", creates one with the AWS CLI and pipes it straight into the cluster.
