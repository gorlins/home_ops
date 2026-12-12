---
type: Decision
title: Record decisions as immutable records
description: Each decision is a dated MADR-shaped concept in decisions/, not edited after merge except lifecycle metadata, superseded by later records, with a live index.
tags: [decision, okf, decisions]
x-home-ops-decided: 2026-12-11
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-11T14:50:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T03:13:04Z", x-home-ops-via: pr }
sources:
  - id: guide
    resource: ../okf/decision-records.md
  - id: conventions
    resource: ../conventions.md
---

# Context and problem

Decisions lived inline in the topic they affect, under `# Decisions`. A changed decision was edited in place with a
`**Previously:**` line summarising what it replaced. That kept one file per topic, but:

- the original reasoning, date and confidence of a replaced decision were lost, apart from a summary line;
- any edit to a topic made every decision in it unverified (see
  [Verify decisions, not files](2026-12-11-verify-decisions-not-files.md));
- an agent could change a decision's substance inside a large topic diff, where it is easy to miss.

The bundle's founding decision ("Keep homelab knowledge as an OKF bundle", in [Conventions](../conventions.md)) had
rejected numbered ADRs, because they order decisions by time and scatter a topic across many files.

# Decision drivers

- Trust in a decision should not decay when unrelated text changes.
- The history of why a choice changed is the hardest thing to reconstruct later.
- Reading the **current** state must stay cheap: no need to read old records to know what holds now.

# Considered options

1. Keep inline decisions with `**Previously:**` lines.
2. Plain MADR files outside the bundle (`docs/decisions/0001-*.md`).
3. MADR-shaped records inside the OKF bundle, dated, superseded rather than edited, with a live index and topics as the entry point.
4. Option 3 with superseded records moved into a separate folder.

# Outcome

Option 3. This **partly reverses** the rejection of ADRs in Conventions: records are ordered by date, but the topic stays
the entry point and the live index (`decisions/index.md`) lists every current decision in one place, by theme, so
nobody reads history to learn the present. After merge only lifecycle metadata, title prefixes and trivial fixes change.
Records are named by date, not number, so parallel branches don't collide. Existing inline decisions migrate only when
they next change. Details are in [Recording decisions](../okf/decision-records.md).

Rejected: option 1 (lossy history, decaying trust). Option 2 (invisible to the OKF validator, and MADR's `status` and
`type` keys clash with OKF's). Option 4 (moving files breaks links; OKF retires a concept in place with
`status: deprecated` and `superseded_by`, and the live index already separates superseded records).

# Consequences

- Good: each decision has a durable trust state and full history.
- Good: changing a decision shows up as a new file in the PR.
- Bad: more files, and two formats until older decisions migrate.
- Bad: MADR tools (adr-log, log4brains) won't read the OKF-keyed frontmatter as-is.
