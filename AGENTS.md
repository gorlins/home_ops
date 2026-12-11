# Agent guide

This is a homelab GitOps repo: a Talos Linux cluster on Proxmox plus a k3s cluster, both reconciled by Flux.

**Read [`knowledge/`](./knowledge/index.md) first.** It is an
[Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) v0.3 bundle,
organised by theme. Each concept describes the current state of a topic and the decisions behind it.
[`knowledge/conventions.md`](./knowledge/conventions.md) explains the format.
Don't reverse a recorded decision without saying so explicitly.

Where documentation goes:

- **Next to the code first.** Explain what a piece of config or code does, and why it looks the way it does,
  in comments and docstrings right beside it, following the usual practice for that file type
  (YAML/JSONC/HCL comments, shell and Python comments, READMEs for a directory). That covers bug details,
  upstream links, version pins and rejected alternatives that only concern that code.
- **The knowledge bundle is for the higher level:** decisions that affect many places, priorities, preferences,
  trade-offs between options, and how the pieces fit together. A concept should point to the code rather than
  repeat its comments. Don't move existing knowledge into comments unless asked; apply this to what you write.
- **Mark workarounds as temporary.** A workaround for an upstream bug or missing feature gets a `TODO:` comment
  at the code that says what it works around, links the upstream issue or source if there is one, and says
  when it can be removed (e.g. `# TODO: remove once <project> fixes <bug> (<link>)`).

**Terraform can destroy data.** Replacing or deleting a Proxmox VM in Terraform also deletes every disk the VM owns,
including data disks such as a Docker host's `/var/lib/docker` disk (see `knowledge/apps/compose-stacks.md`). Before
writing a change that could replace a VM (for example `import_from`, `vm_id`, Ignition or cloud-init that forces
replacement, or renaming or removing a module), check the plan for `must be replaced` or `destroy` on any VM. If one
appears, stop and tell the owner which disks it would delete. Never run `terraform apply` or `destroy` on such a plan
yourself; the owner moves the data disk off first (`NOTES.md`, "Move Docker's data directory to its own disk").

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
- **This repo is public**, and so are the knowledge bundle, PRs and commit messages. Weaknesses that can be read from the repo
  itself may be documented. Never write live state the repo doesn't show (forwarded ports, actual token scopes, firewall rules,
  firmware versions or patch state, personal details, or where keys and secrets are backed up or stored outside the repo,
  including which password manager or service holds them; say "backed up offline" instead). A service the repo's config itself
  integrates with (for example an External Secrets provider) can be named, because the config already shows it. Report that to the owner in chat, or record it in a
  draft GitHub security advisory if the owner asks (never publish one)
  (rule 5 in `knowledge/conventions.md`).
- Never put secrets in the knowledge bundle. Kubernetes secrets go in `*.sops.yaml`, Terraform secrets in `*.enc.yaml`.

Layout: the Talos cluster's apps live in `kubernetes/apps/<namespace>/<app>/` (`ks.yaml` + `app/`).
The k3s cluster lives in `clusters/k3s` + `clusters/infra`, which is the layout to converge on.
Talos config is in `talos/` (talhelper), Proxmox templates in `proxmox.tf`, disabled apps in `archived/`,
and runbook snippets in `NOTES.md`.
