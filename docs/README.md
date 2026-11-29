# Home Ops Knowledge Base

This directory holds the reasoning behind this homelab: what exists, why it is
set up this way, and what is still undecided. The YAML in the rest of the repo
says *what* the setup is. This directory says *why*.

## Layout

| Path | What goes there |
|------|-----------------|
| [`overview.md`](./overview.md) | Map of the whole system: hardware, layers, traffic flow, data flow |
| [`inventory.md`](./inventory.md) | Nodes, addresses, disks, external services |
| [`decisions/`](./decisions/) | Architecture Decision Records (ADRs), one per decision, numbered |
| [`open-questions.md`](./open-questions.md) | Loose ends, half-finished migrations, things to decide |
| [`../NOTES.md`](../NOTES.md) | Operational runbook snippets (commands you run) |

## Format

Everything is plain Markdown with YAML front matter, so it stays readable on
GitHub and works with Obsidian, Foam, MkDocs, Backstage TechDocs, or any static
site generator without changes.

- **Decisions** use a lightweight [MADR](https://adr.github.io/madr/) shape:
  context, decision, alternatives considered, consequences.
  Copy [`decisions/_template.md`](./decisions/_template.md) to start a new one.
- **Front matter** is the machine-readable part. Keep the keys consistent:

  ```yaml
  ---
  id: ADR-0007            # stable, never reused
  title: Tiered storage
  status: accepted        # proposed | accepted | deprecated | superseded
  date: 2026-11-29        # when this record was written or last changed
  tags: [storage, ceph]
  confidence: inferred    # confirmed | inferred (reconstructed from the repo; needs owner review)
  superseded_by:          # ADR id, if status is superseded
  ---
  ```

- **Link, don't copy.** Point to config files with relative paths, for example
  `../../talos/talconfig.yaml`, so the doc and the config cannot drift apart unnoticed.
- **Decisions are append-only.** When you change your mind, write a new ADR
  that supersedes the old one, and set the old one's `status: superseded`.
  The history of *why you changed* is the most valuable part.

## Rules for writing here

1. **No secrets.** This repo may be public. Nothing goes here that would not be
   safe in a public repo. Secrets stay in `*.sops.yaml`.
2. **Write the "why" while it's fresh.** A two-line ADR written today beats a
   perfect one that never gets written.
3. **Mark guesses.** `confidence: inferred` means "reconstructed from the code,
   not confirmed by the owner." Change it to `confirmed` once you've reviewed it.
