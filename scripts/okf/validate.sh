#!/usr/bin/env bash
# Run the Open Knowledge Format reference validator against the knowledge bundle.
#
# The validator isn't published as a package or a GitHub Action, so this script fetches it
# from the OKF repo at a pinned commit (Renovate bumps OKF_REF) and caches it locally.
#
# Usage: scripts/okf/validate.sh [BUNDLE_ROOT] [validate.py options]
#        (defaults: knowledge/ --strict). Needs Python 3.9+ with PyYAML; set PYTHON to choose the interpreter.
set -euo pipefail

# renovate: datasource=git-refs depName=https://github.com/open-knowledge-format/open-knowledge-format currentValue=main
OKF_REF=dfef2d1572aba0f9a1b7d305f6cf02836b62cce1

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE_DIR="${XDG_CACHE_HOME:-${HOME}/.cache}/okf-validate/${OKF_REF}"
VALIDATOR="${CACHE_DIR}/validate.py"
URL="https://raw.githubusercontent.com/open-knowledge-format/open-knowledge-format/${OKF_REF}/skills/okf-generate/scripts/validate.py"

if [[ ! -s "${VALIDATOR}" ]]; then
  mkdir -p "${CACHE_DIR}"
  curl --fail --silent --show-error --location --retry 3 --output "${VALIDATOR}.tmp" "${URL}"
  mv "${VALIDATOR}.tmp" "${VALIDATOR}"
fi

if [[ $# -eq 0 ]]; then
  set -- "${REPO_ROOT}/knowledge" --strict
fi

# -I: isolated mode, so nothing from the cache or current directory is imported.
exec "${PYTHON:-python3}" -I "${VALIDATOR}" "$@"
