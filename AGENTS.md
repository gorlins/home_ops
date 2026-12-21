# Agent guide

This is a homelab GitOps repo: a Talos Linux cluster on Proxmox plus a k3s cluster, both reconciled by Flux.

**Read [`knowledge/`](./knowledge/index.md) first.** It is an
[Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) v0.3 bundle,
organised by theme. Each concept describes the current state of a topic and the decisions behind it.
[`knowledge/conventions.md`](./knowledge/conventions.md) explains the format.
Don't reverse a recorded decision without saying so explicitly.
Treat what is on `main` as verified by the owner and act on it; don't audit its trust (no `git blame`, no checking
`verified` entries) on routine tasks. Check provenance only when a decision could cause a major problem **and** is in
doubt for another reason ([`knowledge/okf/trust.md`](./knowledge/okf/trust.md)). The live list of current decisions
is [`knowledge/decisions/index.md`](./knowledge/decisions/index.md).

Where documentation goes:

- **Next to the code first.** Explain what a piece of config or code does, and why it looks the way it does,
  in comments and docstrings right beside it, following the usual practice for that file type
  (YAML/JSONC/HCL comments, shell and Python comments, READMEs for a directory). That covers bug details,
  upstream links, version pins and rejected alternatives that only concern that code.
- **The knowledge bundle is for the higher level:** decisions that affect many places, priorities, preferences,
  trade-offs between options, and how the pieces fit together. A concept should point to the code rather than
  repeat its comments. Don't move existing knowledge into comments unless asked; apply this to what you write.
- **One concept, one place.** Document only what the code doesn't already make obvious, mostly the non-obvious why.
  Don't restate config (e.g. which roles a host runs, beside the play that assigns them) or compile lists of things
  defined elsewhere (every stack, every role that reads a store): they go stale and turn each change into edits in
  several files. Each concept is documented once, in its one obvious place; elsewhere, link to it.
- **One concept per line.** In Markdown and in comments, put each idea that might change on its own line
  (semantic line breaks), rather than filling or wrapping a paragraph by width.
  A later edit to one idea then shows in a diff as a change to that line only,
  not to the unrelated text that happened to share it.
  Markdown renders consecutive lines as one paragraph, so the output looks the same.
  Write new and edited text this way; don't reflow existing text just to apply it.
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

- Update the concept that covers it (its current state) and bump `generated.at`, to a time no later than the commit.
- Record a new or changed decision as a record in `knowledge/decisions/`, not by editing it in place: supersede the
  old record, link the new one from the topic, and update `knowledge/decisions/index.md`
  (see [`knowledge/okf/decision-records.md`](./knowledge/okf/decision-records.md)).
- A PR that changes concepts can't merge until the owner signs off: CI (`OKF Validate`) fails on any changed concept
  without a current human `verified` event. When the owner says the PR is verified or good to merge, record it with
  `uv run scripts/okf/verify.py stamp --actor gorlins --at <time of the sign-off>` and push. Never stamp on your own
  judgement, before the sign-off, or for changes pushed after it
  (see [`knowledge/okf/trust.md`](./knowledge/okf/trust.md)).
- Add a dated entry to `knowledge/log.md` for meaningful changes.
- Adding or removing a dependency that doesn't come from its official source (a mirror, rebuild, generic chart,
  fork, or one-person project): update [`knowledge/security/third-party-dependencies.md`](./knowledge/security/third-party-dependencies.md).
- If it resolves something in `knowledge/open-questions.md`, remove that bullet.
- Keep `index.md` files in sync when adding or moving concepts.
- Keep each PR to one concern. Work that depends on another PR is a separate PR stacked on it, retargeted to `main`
  once that one merges. A migration done app by app is one PR per app.
- No hanging branches: when an approach is dropped, still merge what was learned (knowledge, the code removed,
  commented out or switched off) rather than leaving the PR open.
- Work on a branch named for the change, `<type>/<short-description>` with a conventional-commit type
  (e.g. `fix/rook-cephcsi-pin-x86-64-v2`), not a generated or random name. If your environment assigned
  a random branch name, create a meaningful one before pushing.
- Run `scripts/okf/validate.sh` before pushing. CI runs it too (`OKF Validate`).
- Label your PRs by hand with the repo's existing `area/*` labels where it helps; no workflow labels them.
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
and old runbook snippets in `NOTES.md`, which is legacy: don't add to it; how-tos go in the knowledge bundle.

How the owner wants infrastructure built:

- **Declarative.** Infrastructure changes go through code (Ansible, Terraform, Flux), never ad-hoc commands; read-only
  inspection is fine. The exception is a dedicated UI built for the job (the Ceph dashboard, OMV, Backrest): rare or
  complex one-off settings are made there and may live on the host, rather than in tasks that wrap raw commands.
- **Judge options on the ideal end state**, not on the cost of migrating to it.
- **Nothing depends on one machine:** no single-node cluster on bare metal; a single node is fine as a Proxmox HA VM.
- **Config close to upstream defaults**, overriding only on purpose.
