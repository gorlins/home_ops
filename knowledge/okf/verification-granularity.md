---
type: Proposal
title: Verification granularity
description: Track human verification per decision rather than per file, and leave facts that config can show to machine checks.
tags: [meta, docs, okf, trust]
status: draft
generated: { by: "process:claude-code", at: "2026-12-11T14:30:00Z" }
sources:
  - id: conventions
    resource: ../conventions.md
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Proposal

OKF puts trust metadata on a file: one `generated`, one `verified` list per concept. The spec is explicit that a thing
with its own trust state should be its own concept (§10.1, "each computation has its own trust state"). A topic concept
here mixes three kinds of content, and each deserves a different kind of check:

| Content | Example | Who can check it | Unit of verification |
| :---- | :---- | :---- | :---- |
| **Facts** that the repo shows | a node's IP, which chart a namespace runs | a machine, against `sources` | none by a human: link the config (rule 2) and let drift checks catch it |
| **Facts** the repo doesn't show | which disk is in which node, what a vendor UI is set to | the owner | the sentence, via a merged PR (accepted) or an inline marker |
| **Decisions**, priorities, preferences | "Ubuntu for stateful Docker hosts" | only the owner | the decision |

So the proposed unit of human verification is **the decision**, not the file. Facts are left to merge-based acceptance
([Merge as verification](merge-as-verification.md)) and, where they can be read from config, to `sources` and machine
checks. File-level `verified` stays, but means "I re-read the whole concept", which will be rare.

## How a decision carries its own verification

Two options, which can coexist during a migration:

1. **Inline, in a topic concept** (today's format, made explicit). Each decision's metadata line already has
   `**Confidence:** confirmed | inferred`. Add who and when, so the label can be checked and goes stale on its own:

   ```markdown
   - **Decided:** 2026-12-10 · **Confidence:** confirmed (gorlins, 2026-12-11, PR #NNN)
   ```

   An agent sets it when the owner confirms that one decision (chat, or a line comment that is just `confirmed`),
   and resets it to `inferred` if it rewrites the decision's substance. Tools can't read it, since it is body text,
   but agents and people can.

2. **As its own concept**, a [decision record](decision-records.md). The record's frontmatter `verified` then applies to
   exactly one decision, which is what OKF's trust tiers were designed for, and an immutable record never goes stale.

Recommendation: new decisions as records (option 2); existing inline decisions keep option 1 until they next change.

## Single facts

Don't add per-fact markers for facts the repo shows; link the source instead. For a fact the repo can't show and an agent
isn't sure of, say so in the sentence ("unconfirmed:", or "per the old repo, not checked"), so the reviewer sees it in
the diff and either corrects it or merges it as-is. Merging accepts it with that caveat attached.

# Decisions

## Verify decisions, not files

- **Proposed:** 2026-12-11 · **Confidence:** inferred · **Status:** not decided

**Why:** What only the owner can vouch for is intent: decisions, priorities and preferences. Those are also the parts an
agent most often reconstructs wrongly (`Confidence: inferred`). Facts drift with the config and are better caught by
comparing against `sources` than by a person re-reading prose. File-level sign-off throws away a whole review whenever one
paragraph changes ([Current practice](current-practice.md)).

**Alternatives:**
- *Per-section frontmatter* (a YAML block under each `##`). Not part of OKF; no tool would read it, and it is noisy.
- *Split every topic into one concept per fact.* Matches the spec's trust model exactly, but makes the bundle unreadable.
- *Keep file-level only.* Simple, but it decays, as measured.

**Trade-offs:** Inline markers are body text that OKF tools ignore. A mix of inline decisions and decision records means
two places to look until older decisions migrate.
