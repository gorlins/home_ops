# Agent guide

This is a homelab GitOps repo: Talos Linux on Proxmox, reconciled by Flux.

**Read [`docs/`](./docs/README.md) first.** It holds the system overview,
inventory, and the decision log (`docs/decisions/`) explaining why things are
the way they are. Don't re-litigate an accepted ADR without saying so explicitly.

When you make a change:

- If it changes or reverses a decision, add a new ADR (copy `docs/decisions/_template.md`,
  next free number) and mark the old one `superseded`. Update `docs/decisions/README.md`.
- If it resolves something in `docs/open-questions.md`, remove that bullet.
- If it changes nodes, IPs or external services, update `docs/inventory.md`.
- Never put secrets in docs. Kubernetes secrets go in `*.sops.yaml`, Terraform secrets in `*.enc.yaml`.

Layout: apps live in `kubernetes/apps/<namespace>/<app>/` (`ks.yaml` + `app/`);
Talos config in `talos/` (talhelper); Proxmox templates in `proxmox.tf`;
disabled apps in `archived/`; runbook snippets in `NOTES.md`.
