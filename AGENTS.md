# Agent guide

This is a homelab GitOps repo: a Talos Linux cluster on Proxmox plus a k3s cluster, both reconciled by Flux.

**Read [`knowledge/`](./knowledge/index.md) first.** It is an
[Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) v0.3 bundle,
organised by theme. Each concept describes the current state of a topic and the decisions behind it.
[`knowledge/conventions.md`](./knowledge/conventions.md) explains the format.
Don't reverse a recorded decision without saying so explicitly.

When you make a change:

- Update the concept that covers it: its current state, and its `# Decisions` section if the reasoning changed.
  Keep the old reasoning as a `**Previously:**` line. Bump `generated.at`.
- Never add a `verified` entry on your own judgement. Add one only when the owner explicitly says
  which concepts they've verified, following "Verification on request" in `knowledge/conventions.md`.
- Add a dated entry to `knowledge/log.md` for meaningful changes.
- If it resolves something in `knowledge/open-questions.md`, remove that bullet.
- Keep `index.md` files in sync when adding or moving concepts.
- Work on a branch named for the change, `<type>/<short-description>` with a conventional-commit type
  (e.g. `fix/rook-cephcsi-pin-x86-64-v2`), not a generated or random name. If your environment assigned
  a random branch name, create a meaningful one before pushing.
- Run `scripts/okf/validate.sh` before pushing. CI runs it too (`OKF Validate`).
- Never put secrets in the knowledge bundle. Kubernetes secrets go in `*.sops.yaml`, Terraform secrets in `*.enc.yaml`.

Layout: the Talos cluster's apps live in `kubernetes/apps/<namespace>/<app>/` (`ks.yaml` + `app/`).
The k3s cluster lives in `clusters/k3s` + `clusters/infra`, which is the layout to converge on.
Talos config is in `talos/` (talhelper), Proxmox templates in `proxmox.tf`, disabled apps in `archived/`,
and runbook snippets in `NOTES.md`.
