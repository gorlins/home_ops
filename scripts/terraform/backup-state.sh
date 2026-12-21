#!/usr/bin/env bash
# Keep an encrypted copy of the Terraform state outside Ceph, after anything that changes it.
#
# The state's own bucket on Ceph RGW is versioned, which covers a bad apply but not losing Ceph. This script pulls
# the current state, encrypts it with SOPS to the infra key (the `*.enc.yaml` rule in .sops.yaml), keeps it under
# .private/tfstate/ (git-ignored) and uploads it to an off-site bucket on Backblaze B2. Terraform state holds
# secrets, so it only ever leaves this machine encrypted; restoring needs the infra age key, which is backed up offline.
#
# `task terraform:apply` runs it after every apply. Run it by hand after other commands that write state
# (`terraform state mv|rm`, `import`). It skips a state it has already copied (same lineage and serial).
#
# Off-site: set TFSTATE_OFFSITE to the destination prefix (e.g. s3://<bucket>/home-ops). The upload uses the AWS
# profile in TFSTATE_OFFSITE_PROFILE (default `home-ops-tfstate-offsite`), whose endpoint_url points at B2.
# TFSTATE_OFFSITE=none makes only the local copy; a later run won't upload that serial, so use it only for testing.
#
# Restore: sops decrypt --input-type yaml --output-type binary <file> > terraform.tfstate && terraform state push terraform.tfstate
# (knowledge/hardware/terraform-state.md).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCAL_DIR="${REPO_ROOT}/.private/tfstate"
OFFSITE="${TFSTATE_OFFSITE:?set TFSTATE_OFFSITE to the off-site prefix (s3://<bucket>/home-ops), or none}"
OFFSITE_PROFILE="${TFSTATE_OFFSITE_PROFILE:-home-ops-tfstate-offsite}"

# sops finds .sops.yaml by walking up from the working directory.
cd "${REPO_ROOT}"

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
chmod 700 "${tmp}"

terraform state pull > "${tmp}/state.json"
serial="$(yq -p json '.serial' "${tmp}/state.json")"
lineage="$(yq -p json '.lineage' "${tmp}/state.json")"
id="${lineage:0:8}-${serial}"

mkdir -p "${LOCAL_DIR}"
if compgen -G "${LOCAL_DIR}/*-${id}.tfstate.enc.yaml" > /dev/null; then
  echo "State ${id} is already backed up; nothing to do."
  exit 0
fi

name="$(date -u +%Y%m%dT%H%M%SZ)-${id}.tfstate.enc.yaml"
# --filename-override picks the creation rule (and so the infra key) as if the file were already named.
sops encrypt --input-type binary --output-type yaml --filename-override "${name}" "${tmp}/state.json" > "${tmp}/${name}"

if [[ "${OFFSITE}" != none ]]; then
  aws s3 cp --profile "${OFFSITE_PROFILE}" --only-show-errors "${tmp}/${name}" "${OFFSITE%/}/${name}"
  echo "Uploaded ${name} to ${OFFSITE%/}/"
else
  echo "WARNING: TFSTATE_OFFSITE=none; state ${id} has no off-site copy." >&2
fi

# Written last, so a failed upload is retried on the next run instead of being skipped as done.
mv "${tmp}/${name}" "${LOCAL_DIR}/${name}"
echo "Saved .private/tfstate/${name}"
