---
type: Proposal
title: Decision records
description: Record each decision as a dated, immutable concept in MADR shape, superseded by later records instead of edited, and linked from its topic.
tags: [meta, docs, okf, decisions]
status: draft
generated: { by: "process:claude-code", at: "2026-12-11T14:30:00Z" }
sources:
  - id: conventions
    resource: ../conventions.md
  - id: madr
    resource: https://github.com/adr/madr/blob/main/template/adr-template.md
    title: MADR (Markdown Any Decision Records) template
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Proposal

Record each new decision as **its own concept**, written once when it is made and not edited afterwards except for
lifecycle metadata. A later decision that changes it is a **new record** that supersedes the old one. Topic concepts keep
their current-state description and, under `# Decisions`, a short list linking the records that apply.

This partly reverses the decision in [Conventions](../conventions.md) ("Keep homelab knowledge as an OKF bundle"), which
rejected numbered ADRs because they order decisions by time and scatter a topic across files. The hybrid below keeps the
topic as the entry point, so a reader still starts from "Proxmox", not from a list of dates.

## Why records

- **Trust that doesn't decay.** A record's `generated.at` never moves, so a `verified` entry on it, or its acceptance by
  merge, stays current. Today an edit anywhere in a topic stales the review of every decision in it.
- **Verification at the right grain.** One record, one decision, one trust state: exactly OKF's model (§10.1).
- **Real history.** The original reasoning, date and confidence survive intact; `**Previously:**` lines only summarise.
- **Agents can't silently rewrite intent.** Changing a decision means writing a new record the owner sees as a new file
  in the PR, not an edit buried in a topic diff.

## Shape

Files go in `knowledge/decisions/`, named `YYYY-MM-DD-<slug>.md` (date, not a sequence number: parallel branches would
collide on numbers). Body sections follow the [MADR](https://adr.github.io/madr/) template, trimmed to what this bundle
already writes. The frontmatter is OKF's, because the validator and OKF tools read it; MADR's own keys `status`, `type`
and `tags` collide with OKF keys of the same name, so MADR's values are mapped:

```markdown
---
type: Decision
title: Run stateful Docker hosts on Ubuntu, not Fedora CoreOS
description: komodo and nextcloud-aio move to Ubuntu 26.04 with Ansible; CoreOS kept for k3s nodes.
tags: [decision, proxmox, os]
status: stable                       # MADR proposed -> draft, accepted -> stable, superseded/rejected -> deprecated
superseded_by: 2027-01-05-...md      # only once a later record replaces this one
x-home-ops-decided: 2026-12-10       # MADR "date"
x-home-ops-supersedes: [2026-12-09-coreos-for-docker-hosts.md]
generated: { by: "process:claude-code", at: "2026-12-10T13:00:00Z" }
sources:
  - id: topic
    resource: ../hardware/proxmox.md
---

# Context and problem
# Decision drivers          (optional)
# Considered options
# Outcome                   chosen option and why; rejected options and why
# Consequences              trade-offs, good and bad
# Confirmation              (optional) how to tell the decision is being followed
```

The topic links it under `# Decisions` with one line, newest first:

```markdown
- [Ubuntu for stateful Docker hosts](../decisions/2026-12-10-ubuntu-for-docker-hosts.md) (2026-12-10, confirmed)
```

## Immutability rules

- After merge, only lifecycle fields change: `status`, `superseded_by`, and a `verified` entry. Typos and broken links may be
  fixed without bumping `generated.at` (a trivial edit, per spec §5.2).
- A changed decision is a new record with `x-home-ops-supersedes`; the old one becomes `status: deprecated` with
  `superseded_by`, which is OKF's own retire-and-replace mechanism (§5.4), so tools that filter to current knowledge follow it.
- A record proposed but not adopted (like the `Proposed ... Status: not decided` decisions today) is `status: draft`, and
  becomes `stable` or `deprecated` when decided. That is the one content edit allowed, and it bumps `generated.at`.
- `log.md` keeps a one-line `**Decision**` entry linking the record.

## Migration

Don't convert the ~40 existing inline decisions in one go. New decisions are written as records. An existing inline
decision moves to a record when it next changes: the old reasoning becomes a deprecated record (dated with its original
`Decided`), and the change becomes the new one. Inline decisions that never change stay inline.

# Decisions

## Adopt immutable decision records alongside topic concepts

- **Proposed:** 2026-12-11 · **Confidence:** inferred · **Status:** not decided

**Why:** It gives each decision its own, durable trust state and keeps the history of why choices changed, which is the
part of this bundle hardest to reconstruct later. Keeping the topic as the index answers the original objection to ADRs.

**Alternatives:**
- *Keep inline decisions with `**Previously:**`* (today). One file per topic, but trust decays and history is lossy.
- *Plain MADR* (`docs/decisions/0001-*.md`, MADR frontmatter). Familiar format with existing tooling, but outside the OKF
  bundle, invisible to the validator, and its `status`/`type` keys clash with OKF's.
- *Per-theme `decisions/` folders* (`hardware/decisions/...`). Keeps records near their topic, but many decisions span
  themes; tags and the topic's link list already group them.

**Trade-offs:** More files, and a reader follows a link to see the full reasoning. Two formats coexist until older
decisions migrate. MADR tools (adr-log, log4brains) won't read the OKF-keyed frontmatter as-is.
