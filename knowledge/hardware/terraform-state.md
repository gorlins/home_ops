---
type: Platform Component
title: Terraform state
description: Terraform state in a versioned Ceph RGW bucket with S3 lockfile locking, plus an encrypted off-site copy on B2 after every apply.
tags: [terraform, iac, ceph, s3, backup]
generated: { by: "process:claude-code", at: "2026-12-21T11:35:25Z" }
sources:
  - id: main-tf
    resource: ../../main.tf
  - id: backup-script
    resource: ../../scripts/terraform/backup-state.sh
  - id: taskfile
    resource: ../../.taskfiles/terraform/Taskfile.yaml
  - id: pve-ceph-role
    resource: ../../ansible/roles/pve_ceph
---

# Current state

- The root module's state is in the `tfstate` bucket on the Proxmox cluster's Ceph RGW
  ([Proxmox](proxmox.md), S3 at `https://ceph.<domain>:7443`), key `home-ops/terraform.tfstate`, through Terraform's
  [`s3` backend](../../main.tf) with `use_lockfile` (S3 conditional writes, no DynamoDB). The bucket is versioned, so
  every apply keeps the previous state as an older version.
- The backend reads the endpoint and keys from the `home-ops-tfstate` AWS profile on the admin laptop, which keeps
  the domain out of the repo and apart from the AWS provider's own session (`aws.tf`).
- After every apply, [`backup-state.sh`](../../scripts/terraform/backup-state.sh) (run by `task terraform:apply`)
  encrypts the state with SOPS to the infra key and writes it to `.private/tfstate/` and to a versioned
  bucket on Backblaze B2. The B2 key can only write, so a stolen laptop key can neither read nor delete old copies.
- The RGW user and both buckets are made by hand (below): Terraform can't create the bucket it keeps its own state in,
  and the `pve_ceph` role leaves RGW's users and buckets alone.

Why: [Terraform state in Ceph RGW, with an encrypted off-site copy](../decisions/2026-12-21-terraform-state-in-ceph-rgw.md).

# Set it up (once)

On a Proxmox node, make the S3 user (RGW prints its keys; they never go in git):

```bash
radosgw-admin user create --uid=terraform --display-name="Terraform state" --max-buckets=1
```

On the admin laptop, add the profiles (`~/.aws/config`; keys in `~/.aws/credentials` under the same names):

```ini
[profile home-ops-tfstate]
endpoint_url = https://ceph.<domain>:7443
region = us-east-1
s3 =
  addressing_style = path

[profile home-ops-tfstate-offsite]
endpoint_url = https://s3.<b2-region>.backblazeb2.com
region = <b2-region>
request_checksum_calculation = when_required
response_checksum_validation = when_required
```

Create the RGW bucket, turn on versioning, and expire old versions and the lock file's delete markers after 90 days
(the off-site copies keep everything):

```bash
p=--profile=home-ops-tfstate
aws s3api create-bucket $p --bucket tfstate
aws s3api put-bucket-versioning $p --bucket tfstate --versioning-configuration Status=Enabled
aws s3api put-bucket-lifecycle-configuration $p --bucket tfstate --lifecycle-configuration '{"Rules":[{"ID":"old-versions","Status":"Enabled","Filter":{},"NoncurrentVersionExpiration":{"NoncurrentDays":90},"Expiration":{"ExpiredObjectDeleteMarker":true}}]}'
```

In the B2 web UI, make a private bucket (B2 keeps every version by default) and an application key restricted to it
with only `writeFiles`, for the `home-ops-tfstate-offsite` profile. Set `TFSTATE_OFFSITE=s3://<bucket>/home-ops`
in your shell or `.mise.local.toml`.

# Move the state off HCP Terraform (once)

1. On `main` (still the `cloud` block): `terraform init`, check `terraform plan` shows no changes, then
   `terraform state pull > .private/hcp.tfstate`. Lock the HCP workspace in its UI so nothing else writes to it.
2. On the branch with the `s3` backend: `terraform init -reconfigure`, then `terraform state push .private/hcp.tfstate`.
3. `terraform plan` must show no changes.
4. Check locking: leave `terraform apply` waiting at its prompt and run `terraform plan` in a second shell; it must fail
   with `Error acquiring the state lock`. Answer `no` to the first.
5. `task terraform:backup-state` for the first off-site copy, then delete `.private/hcp.tfstate` (plain text, with
   secrets). Once merged, delete the HCP workspace and `terraform logout`.

# Restore

From an older version in RGW: download it with `aws s3api get-object --version-id …`, then `terraform state push -force`.
If Ceph is gone, take the newest copy from `.private/tfstate/` or B2 (download it with a read key kept offline), then
`sops decrypt --input-type yaml --output-type binary <file> > terraform.tfstate` and push it to whichever backend is
up (a `local` backend works while Ceph is rebuilt).
