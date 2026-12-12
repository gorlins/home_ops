---
type: Decision
title: Verify decisions, not files
description: The unit of explicit human review is the decision (its own record), not the topic file; facts the repo shows are checked against config.
tags: [decision, okf, trust]
x-home-ops-decided: 2026-12-11
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-12T02:11:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T03:13:04Z", x-home-ops-via: pr }
sources:
  - id: guide
    resource: ../okf/trust.md
---

# Context and problem

OKF puts trust on a file: one `generated`, one `verified` list per concept. Topic concepts here hold a dozen decisions
and dozens of facts each (see [Proxmox](../hardware/proxmox.md)). Signing off one new decision meant re-reading, and
re-verifying, the whole file, and any edit to one paragraph discarded the review of all the rest. Below file level the
only mechanism was a decision's `**Confidence:** confirmed | inferred`.

The spec's own guidance is that a thing with its own trust state should be its own concept (§10.1).

# Considered options

1. Keep file-level verification only.
2. Per-section metadata (a YAML block under each heading).
3. One concept per fact.
4. Per-decision verification through decision records, with facts left to `sources` and merge acceptance.

# Outcome

Option 4. Only the owner can vouch for intent (decisions, priorities, preferences), so that is the unit of explicit
review. Each decision is its own record with its own `verified` list
([Record decisions as immutable records](2026-12-11-immutable-decision-records.md)); older inline decisions keep their
`Confidence` label. Facts the repo shows are linked through `sources` and checked against the config. Other facts are
covered by the owner's sign-off on the PR, with any doubt written into the sentence.

Rejected: option 1 (decays, see [Merge to main counts as verification](2026-12-11-merge-to-main-counts-as-verification.md)).
Option 2 (not OKF, no tool reads it, noisy). Option 3 (exactly OKF's model, but the bundle would become unreadable).

# Consequences

- Good: a review of one decision is never undone by edits elsewhere.
- Good: review effort goes where only the owner can help.
- Bad: until older inline decisions migrate, there are two formats to read.
