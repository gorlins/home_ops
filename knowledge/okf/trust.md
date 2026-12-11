---
type: Guide
title: Trust and verification
description: What counts as verified in this bundle (merge to main, explicit review, per decision), and how agents should read trust without auditing it.
tags: [meta, docs, okf, trust]
generated: { by: "process:claude-code", at: "2026-12-11T14:50:00Z" }
sources:
  - id: stamp-script
    resource: ../../scripts/okf/stamp_merge.py
  - id: stamp-workflow
    resource: ../../.github/workflows/okf-stamp-merge.yaml
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Levels of trust

OKF records trust in frontmatter: `generated` (who wrote the content, and when it last meaningfully changed) and
`verified` (who confirmed it, and when). A `verified` event counts only while its `at` is no earlier than
`generated.at` (spec §5.3). This bundle uses three levels:

| Level | Reached by | Recorded as |
| :---- | :---- | :---- |
| **Unverified** | Written by an agent and not on `main` yet (a branch or open PR) | `generated.by: process:...`, no current `verified` |
| **Accepted** | Landed on `main`, by a merge or a push from a person | git history, and a `verified` event with `x-home-ops-via: merge` |
| **Reviewed** | The owner explicitly confirms a concept or a decision | a `verified` event without `x-home-ops-via`, or a decision's confidence set to `confirmed` |

Merging is the main way content becomes trusted. Whoever lands a change on `main` has read the diff and was content
to land it, so **everything on `main` is accepted**. It is recorded twice, which is deliberate:

- **git** has it per line: `git blame` on `main` says which commit last changed each line, so one changed
  paragraph doesn't cast doubt on the rest of the file.
- **frontmatter** has it per concept: after each push to `main` by a person,
  [`OKF Stamp Merge`](../../.github/workflows/okf-stamp-merge.yaml) runs
  [`stamp_merge.py`](../../scripts/okf/stamp_merge.py), which adds
  `{ by: "human:<login>", at: <time it landed>, x-home-ops-via: merge }` to each concept the push changed, unless it
  already has a current `verified` event. The newest explicit review is kept below it as history. OKF tools then show
  merged concepts as human-reviewed. A one-off `workflow_dispatch` with `all` stamps every concept already on `main`.

Pushes by bots (Renovate's branch automerge, the stamp commit itself) are skipped.

Acceptance keeps labels the reviewer could see. A decision marked `inferred` is accepted *as an inference*, and a
concept or record with `status: draft` is accepted *as a draft*. Merging doesn't make either confirmed or stable.

# What gets verified, and at what grain

Topic concepts mix facts and decisions. They deserve different checks:

- **Facts the repo shows** (an IP, a chart version): linked through `sources` (rule 2 in Conventions). Drift is caught
  by comparing with the config, not by a person re-reading prose.
- **Facts the repo doesn't show** (which disk is in which node): accepted with the merge. If an agent isn't sure of one, it
  says so in the sentence ("unconfirmed:"), so the reviewer sees it in the diff.
- **Decisions, priorities and preferences**: only the owner can vouch for these, so they are the unit of explicit
  review. A [decision record](decision-records.md) is its own concept with its own `verified` list, and since it
  isn't edited after merge, its trust never goes stale. Older decisions still inline in a topic carry
  `**Confidence:** confirmed | inferred` per decision.

# How agents read trust

- **Treat `knowledge/` on `main` as accepted, and act on it.** Don't audit trust as part of routine work: no
  `git blame`, no checking `verified` entries, before ordinary tasks.
- Check provenance only when it really matters: a decision looks likely to cause a major problem (data loss, a security
  gap, a costly rebuild) **and** is in doubt for another reason, for example the config contradicts it, it is marked
  `inferred`, or it looks out of date. Then look at its `verified` entries and, if needed, `git blame` and the PR that
  landed it, and ask the owner.
- Content on an unmerged branch or PR is unverified, including your own.
- What the owner says in chat or a PR wins over accepted content. Correct the concept.

# Explicit review (on request)

The owner may review a concept or a decision more closely than a merge implies. Agents record it **only** when the
owner explicitly says so, never on their own judgement and never because a PR was approved or merged (the workflow does that):

- Naming concepts ("verified: storage/storage-classes, networking/cilium"), a file-level PR review comment whose entire
  text is `verified` or `confirmed`, or a line comment whose entire text is `verified` verifies the whole concept.
  A line comment whose entire text is `confirmed` confirms that one decision (set its confidence to `confirmed`).
  Any case, optional trailing punctuation.
- Add `{ by: "human:gorlins", at: <time of the statement, RFC 3339 UTC> }` to the `verified` list, replacing any older
  explicit review. Keep the merge stamp. Don't change `generated`.
- Only if `generated.at` is no later than the statement. Otherwise name the concepts that need re-checking.
- If the owner asks for an edit and verification together, make the edit, bump `generated.at`, and use the same time.
- Make it its own commit, with a `**Verification**` entry in `log.md`.

# Keeping the timestamps honest

- Bump `generated.at` on every meaningful change, set to a time **no later than the commit**: a future
  `generated.at` would make every review look stale.
- Trivial edits (typos, formatting, link fixes) don't bump it (spec §5.2), so they don't undo a review.

# Decisions

- [Merge to main counts as verification](../decisions/2026-12-11-merge-to-main-counts-as-verification.md) (2026-12-11)
- [Verify decisions, not files](../decisions/2026-12-11-verify-decisions-not-files.md) (2026-12-11)
