---
type: Guide
title: Current OKF practice in this repo
description: Where the existing OKF guidance lives, what it says about trust and decisions, and where it falls short.
tags: [meta, docs, okf]
generated: { by: "process:claude-code", at: "2026-12-11T14:30:00Z" }
sources:
  - id: conventions
    resource: ../conventions.md
  - id: agents
    resource: ../../AGENTS.md
  - id: validator
    resource: ../../scripts/okf/README.md
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Where the guidance lives

The OKF rules for this repo are spread over a few files. This concept points to them rather than repeating them.

- [`AGENTS.md`](../../AGENTS.md) (and `CLAUDE.md`, which includes it): where documentation goes (comments next to the
  code first, the bundle for cross-cutting decisions), what to update on every change, never adding `verified` on an
  agent's own judgement, and what may be written in a public repo.
- [Conventions](../conventions.md): layout, concept frontmatter, the trust model, "Verification on request",
  how decisions are recorded (`# Decisions`, `**Previously:**`, `Confidence`), and the five rules.
- [`scripts/okf/`](../../scripts/okf/README.md): the reference validator at a pinned upstream commit, run by CI
  (`OKF Validate`) on every PR that touches `knowledge/`.
- [`log.md`](../log.md): dated changes, including `**Verification**` entries.
- The [OKF v0.3 spec](https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md), §5 (provenance,
  trust and lifecycle) and §7 (actors), which the trust model follows.

# What the trust model is today

- An agent writes content with `generated.by: "process:claude-code"` and no `verified` entry. Merging unverified
  content is allowed; the metadata says how far to trust it.
- A concept becomes human-reviewed only through a frontmatter `verified: { by: "human:gorlins", at: ... }` entry. The owner
  adds it, or an agent adds it when the owner names the concept, or leaves a file-level PR comment that is just
  `verified` / `confirmed`, or a line comment that is just `verified`.
- Per the spec (§5.3), a `verified` entry older than `generated.at` no longer counts, so any meaningful edit makes the
  whole concept unverified again.
- Below file level there is one mechanism: a decision's `**Confidence:** confirmed | inferred`, which a line comment
  of just `confirmed` upgrades. Nothing marks a single fact.
- Merging a PR, approving it, or saying "looks good" explicitly does **not** count as verification.

# Where it falls short

**Verification goes stale faster than it is renewed.** On 2026-11-30 the owner verified 15 concepts through PR comments.
By 2026-12-11, 10 of them had been edited since (`generated.at` later than `verified.at`), all through PRs the owner
reviewed and merged, and none had been verified again (the validator reports each as `I204`). Only the 5 concepts nobody touched still count as human-reviewed.
The edits that made them stale were often one decision or one paragraph, but the rule throws away the review of the
whole file.

**The unit is too big.** A topic concept like [Proxmox](../hardware/proxmox.md) holds a dozen decisions and dozens of facts.
Re-reading all of it to sign off one new decision is not something a person will do routinely, so the frontmatter
`verified` field stops being updated.

**The strongest signal is ignored.** Every change to this bundle reaches `main` through a PR the owner reads and merges
(or a commit the owner pushes). The convention treats that as no evidence at all, which is stricter than how the owner
actually works.

**Edited-in-place decisions lose their history.** A decision that changes is rewritten with a `**Previously:**` line.
That keeps the gist but not the original reasoning, its date, or whether the owner confirmed it at the time.

The proposals in this directory address these in turn: [Merge as verification](merge-as-verification.md),
[Verification granularity](verification-granularity.md) and [Decision records](decision-records.md).
