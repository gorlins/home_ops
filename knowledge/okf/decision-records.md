---
type: Guide
title: Recording decisions
description: How to record a decision as a dated, immutable MADR-shaped concept, supersede it later, and keep the live index and topics current.
tags: [meta, docs, okf, decisions]
generated: { by: "process:claude-code", at: "2026-12-19T00:23:54Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-19T00:27:25Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-12T03:13:04Z", x-home-ops-via: pr }
sources:
  - id: madr
    resource: https://github.com/adr/madr/blob/main/template/adr-template.md
    title: MADR (Markdown Any Decision Records) template
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Where decisions live

Three places, each read for a different reason:

1. **[`decisions/index.md`](../decisions/index.md), the live index.** Every current decision on one line, grouped by
   theme, with its outcome as the description. Read this to know what is decided now, without opening any record.
   Superseded and rejected decisions are listed separately below.
2. **The topic concept** (for example [Proxmox](../hardware/proxmox.md)) describes the current state, which already
   reflects its decisions, and lists the records that apply under `# Decisions`, one line each, newest first.
3. **The record** in `knowledge/decisions/` holds the full reasoning, written once when the decision was made. Read it
   to understand or challenge a decision, not to learn what the current state is.

# Writing a record

Write one for every new decision, and for every change to an existing one. Records are for lasting design and
architecture decisions; how to carry out a migration belongs in the plan's text, not in a record. Name it `YYYY-MM-DD-<slug>.md` after the
day it was decided: dates don't collide between parallel branches the way sequence numbers do.

The body follows [MADR](https://adr.github.io/madr/)'s sections, trimmed to what is useful here. The frontmatter is OKF's,
because the validator and OKF tools read it. MADR's own `status`, `type` and `tags` keys clash with OKF keys of the
same name, so MADR's values are mapped onto OKF and `x-home-ops-*` extension keys (spec §4.1):

```markdown
---
type: Decision
title: Run stateful Docker hosts on Ubuntu, not Fedora CoreOS
description: komodo and nextcloud-aio run Ubuntu 26.04 with Ansible; CoreOS stays a candidate for k3s nodes.   # the outcome
tags: [decision, proxmox, os]
status: stable               # MADR proposed -> draft; accepted -> stable; superseded, rejected, deprecated -> deprecated
superseded_by: 2027-01-05-<slug>.md          # only once a later record replaces this one
x-home-ops-decided: 2026-12-10               # MADR "date"
x-home-ops-confidence: confirmed             # confirmed (stated by the owner) | inferred (reconstructed by an agent)
x-home-ops-supersedes: [2026-12-09-<slug>.md]
generated: { by: "process:claude-code", at: "2026-12-10T13:00:00Z" }
sources:
  - id: topic
    resource: ../hardware/proxmox.md
---

# Context and problem       what forced a choice, and the state of things before it
# Decision drivers          (optional)
# Considered options
# Outcome                   the option chosen and why; each rejected option and why
# Consequences              good and bad
# Confirmation              (optional) how to tell the decision is being followed
```

The context describes the state **before** the decision. That is how a record keeps its reasons valid after it changes
the state it describes.

Then, in the same PR: add it to `decisions/index.md`, link it from the topic's `# Decisions` list, update the topic's
current state, and add a `**Decision**` entry to `log.md` linking the record.

# After merge: what may change

A record's substance is fixed once it is on `main`. These edits are allowed, so the current state stays easy to read:

- **Lifecycle:** `status`, `superseded_by`, and the `verified` list.
- **Findability:** prefix the title with `Superseded:` or `Rejected:`, and point the description at the replacement.
- **Trivial fixes:** typos, formatting, broken links. These don't bump `generated.at` (spec §5.2).
- **A draft becoming decided:** a record merged as `status: draft` (proposed, not decided) gets its outcome filled in
  and becomes `stable` or `deprecated`. That bumps `generated.at`.

Records stay where they are. Moving a superseded record to another folder would break links to it; OKF retires a concept
in place with `status: deprecated` and `superseded_by` (spec §5.4), and the live index already separates current from
superseded.

# Changing a decision

Write a new record with `x-home-ops-supersedes`, explaining what changed and why. On the old one set
`status: deprecated`, `superseded_by`, and the `Superseded:` title prefix. Move it to the superseded section of the
live index, and replace its line in the topic.

# Older inline decisions

Decisions written before records existed stay inline in their topic, under `# Decisions`, as `##` subsections:

```markdown
## Use Cilium instead of MetalLB for LoadBalancer IPs

- **Decided:** 2025-xx (approx) · **Confidence:** confirmed | inferred

**Why:** ...
**Alternatives:** ...
**Trade-offs:** ...
```

`Confidence: inferred` means an agent reconstructed it from the repo; the owner didn't state it. Don't convert these in
bulk. When one changes, write the change as a new record, and keep the old reasoning in the topic as a `**Previously:**`
line that links the new record (or move it to a deprecated record dated with its original `Decided` if it is worth
keeping in full). Inline decisions that never change stay inline.

# Decisions

- [Record decisions as immutable records](../decisions/2026-12-11-immutable-decision-records.md) (2026-12-11)
