---
type: Decision
title: Terraform state in Ceph RGW, with an encrypted off-site copy
description: "Terraform state moves off HCP Terraform to a versioned Ceph RGW bucket (s3 backend, use_lockfile); after every apply a SOPS-encrypted copy goes to .private/ and a write-only B2 bucket."
tags: [decision, terraform, iac, ceph, s3, backup]
status: stable
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-21T11:35:25Z" }
sources:
  - id: topic
    resource: ../hardware/terraform-state.md
  - id: main-tf
    resource: ../../main.tf
---

# Context and problem

Terraform state for the Proxmox templates (and the AWS IAM in `aws.tf`) lived in HCP Terraform (org `soybagel`,
workspace `local`). The owner wants fewer external dependencies and to get off HCP. Ceph RGW was set up
on every Proxmox node partly for this ([Proxmox](../hardware/proxmox.md)), but the owner wasn't sure Ceph is reliable
enough to be the only home of the state.

# Decision drivers

- No SaaS in the path of `plan` and `apply`, and no single-maintainer tool.
- Losing Ceph must not lose the state; a bad apply must be undoable.
- State holds secrets, so any copy outside the lab is encrypted, and the repo is public (no domain in it).

# Considered options

1. **Ceph RGW, versioned, with an encrypted off-site copy after each apply** (chosen).
2. **B2 as the backend.** Off-site by default, but Terraform then depends on the internet, and B2's support for the
   conditional writes `use_lockfile` needs wasn't confirmed.
3. **Stay on HCP Terraform.** Works, but it is the external dependency being removed.
4. **Mirror the RGW bucket to B2 on a schedule** (rclone or RGW cloud sync). Another job and host to run, for a file that
   only changes on apply; RGW's cloud sync needs a multisite setup.
5. **A `local` backend with the state in git, SOPS-encrypted.** No locking, and every apply becomes a commit.

# Outcome

Option 1. The state is in the lab, next to what it describes, and Terraform's native `use_lockfile` locking needs no
extra service. It relies on RGW honouring `If-None-Match` on a versioned bucket, which was fixed in Ceph 20 (Tentacle);
the lock check in the setup confirms it on the live cluster. Versioning covers a bad apply.
The off-site copy is taken where the state changes, by the apply wrapper, rather than by a mirror job, encrypted to the
infra key, and written with a B2 key that can't read or delete, so B2 holds every version even if the laptop is compromised.

# Consequences

- Good: no SaaS dependency; history in two places; restoring needs only the infra key, backed up offline.
- Bad: if Ceph is down, Terraform can't plan until the state is restored from the copy into another backend. The things
  it manages are on that Proxmox cluster anyway.
- Bad: a plain `terraform apply` or `state mv` skips the off-site copy; run `task terraform:backup-state` after it.
- RGW isn't supported by Proxmox ([Proxmox](../hardware/proxmox.md)), and keepalived follows nginx, not radosgw.

# Confirmation

`main.tf` has the `s3` backend; the RGW bucket has versioning on; `.private/tfstate/` and the B2 bucket have a copy
whose serial matches `terraform state pull`.
