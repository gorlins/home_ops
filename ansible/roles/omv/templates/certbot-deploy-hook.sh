#!/bin/bash
# {{ ansible_managed }} (ansible/roles/omv).
# certbot deploy hook: put the renewed certificate for {{ omv_certbot_lineage }} into OpenMediaVault and apply it.
# `certbot renew` runs it after each renewal with RENEWED_LINEAGE=/etc/letsencrypt/live/<name>; Ansible also runs it
# on every play, so a host whose OMV copy fell behind catches up.
#
# OMV keeps certificates in its own config database and writes /etc/ssl/{certs,private}/openmediavault-<uuid>.*
# itself, so replacing those files by hand is undone on the next apply. This updates the certificate object through
# omv-rpc (the call the UI makes), creating it the first time. Prints "updated" or "unchanged" for Ansible.
#
# omv-rpc takes its parameters only as an argument, so the private key is briefly visible in the process list to
# other local users. The NAS has no other shell users.
set -euo pipefail

lineage=${RENEWED_LINEAGE:?}
[[ $(basename "$lineage") == {{ omv_certbot_lineage | quote }} ]] || exit 0

comment={{ omv_certificate_comment | quote }}
# OMV_CONFIGOBJECT_NEW_UUID: the uuid that tells OMV to create an object.
# shellcheck source=/dev/null
. /etc/default/openmediavault

rpc() { omv-rpc -u admin "$@"; }

uuids=$(rpc CertificateMgmt getList '{"start": 0, "limit": null}' \
  | jq -r --arg c "$comment" '.data[] | select(.comment == $c) | .uuid')
if [[ $(wc -w <<<"$uuids") -gt 1 ]]; then
  echo "More than one OMV certificate has the comment '$comment'; delete the extras in the UI." >&2
  exit 1
fi

if [[ -n $uuids ]]; then
  current=$(rpc CertificateMgmt get "$(jq -nc --arg u "$uuids" '{uuid: $u}')" | jq -r .certificate)
  if [[ $(echo "$current" | openssl x509 -noout -fingerprint -sha256) == \
        $(openssl x509 -noout -fingerprint -sha256 -in "$lineage/fullchain.pem") ]]; then
    echo unchanged
    exit 0
  fi
fi

rpc CertificateMgmt set "$(jq -nc \
  --arg uuid "${uuids:-$OMV_CONFIGOBJECT_NEW_UUID}" \
  --arg comment "$comment" \
  --rawfile certificate "$lineage/fullchain.pem" \
  --rawfile privatekey "$lineage/privkey.pem" \
  '{uuid: $uuid, certificate: $certificate, privatekey: $privatekey, comment: $comment}')" >/dev/null
rpc Config applyChanges {{ {'modules': omv_certificate_apply_modules, 'force': true} | to_json | quote }} >/dev/null
echo updated
