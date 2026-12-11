---
type: Proposal
title: Merge as verification
description: Treat content merged to main by the owner as human-accepted, derived from git history rather than written into frontmatter.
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

Content on `main` that got there through a **PR the owner merged**, or a commit the owner pushed, is treated as
**accepted by the owner**. That is a human trust signal, one step below an explicit `verified` entry.
Content that is only on a branch or an open PR is unverified, as today.

Three levels, from weakest to strongest:

| Level | How it is reached | Where it is recorded |
| :---- | :---- | :---- |
| unverified | Written by an agent, not merged | `generated.by: process:...`, no `verified` |
| **accepted** (new) | Merged to `main` by `gorlins`, or pushed by `gorlins` | git history: the merge commit and its PR |
| verified | Owner explicitly confirms it (today's "Verification on request") | frontmatter `verified`, or a decision's `Confidence: confirmed` |

Accepted is assessed **per line, not per file**: `git blame` on `main` gives the commit that last changed each line, and
that commit's PR says who merged it. A concept edited in one paragraph keeps the acceptance of every other line. This is
what makes merge-based trust fit the [granularity](verification-granularity.md) problem as well.

## What does not count

- Commits from automation, even on `main`: Renovate's branch automerge pushes minor and patch updates straight to `main`
  with no PR ([Renovate](../gitops/renovate.md)). Anything authored or merged by a bot, or merged by GitHub auto-merge
  that a bot enabled, stays at whatever level it had.
- Merge doesn't change what the reviewer could see. A decision labelled `Confidence: inferred` or a concept with
  `status: draft` is accepted *as an inference* or *as a draft*. Merge does not make it confirmed or stable.
- An explicit `verified` entry or `confirmed` label stays stronger: it says the owner checked the content, where a merge
  says the owner read the diff and was content to land it.
- If the owner says something in chat or a PR that contradicts accepted content, the owner's statement wins, and the
  concept is corrected.

## How agents use it

- When reading `knowledge/` on `main`, treat it as owner-accepted. Don't treat it as unverified just because the
  frontmatter has no current `verified` entry.
- When a claim matters (before a destructive change, or when the config disagrees), check how the line got to `main`:
  `git blame -L <lines> -- <file>`, then `gh api repos/gorlins/home_ops/commits/<sha>/pulls` and that PR's `merged_by`.
- Keep following AGENTS.md: never write a `verified` entry because a PR was merged. Acceptance is derived, not stored.

# Decisions

## Derive acceptance from git instead of stamping frontmatter

- **Proposed:** 2026-12-11 · **Confidence:** inferred · **Status:** not decided

**Why:** git already records, per line, who landed it and when. Writing that into frontmatter again would need a
post-merge commit to `main` by a bot (a GitHub Action with write access), would bump nothing useful for consumers that
already read git, and would be file-grained again, so one merged sentence would look like a review of the whole concept.

**Alternatives:**
- *Stamp `verified` after merge.* An Action adds `verified: { by: "human:gorlins", at: <merged_at>, x-home-ops-via: merge }`
  to each concept the PR touched. OKF tools would show human-reviewed, but the stamp overstates what a merge means,
  claims the whole file, and adds a bot commit after every merge. The spec allows the extension key (§4.1).
- *Stamp `verified` in the PR before merge.* The agent writes the entry with a placeholder time. The time would be wrong
  and the entry would exist before any human acted, which is what AGENTS.md forbids.
- *Keep today's rule.* Merge counts for nothing. Accurate on paper, but in practice verification decays (10 of 15
  reviewed concepts went stale in 11 days, see [Current practice](current-practice.md)).

**Trade-offs:** OKF tools that only read frontmatter will keep showing most concepts as unverified. The bundle's
consumers are agents working in this repo with git and `gh`, so that matters little here. A small script
(`scripts/okf/provenance.sh`, not written yet) could print the accepted/unverified state of each line or decision.
