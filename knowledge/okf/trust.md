---
type: Guide
title: Trust and verification
description: How the owner's sign-off is recorded before merge and checked by CI, what gets verified at what grain, and how agents read trust without auditing it.
tags: [meta, docs, okf, trust]
generated: { by: "process:claude-code", at: "2026-12-12T02:11:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T03:13:04Z", x-home-ops-via: pr }
sources:
  - id: verify-script
    resource: ../../scripts/okf/verify.py
  - id: workflow
    resource: ../../.github/workflows/okf-validate.yaml
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Verified before merge

OKF records trust in frontmatter: `generated` (who wrote the content, and when it last meaningfully changed) and
`verified` (who confirmed it, and when). A `verified` event counts only while its `at` is no earlier than
`generated.at` (spec §5.3).

Here, **nothing an agent writes reaches `main` unverified**, so everything on `main` is verified:

1. An agent changes concepts on a branch and opens a PR. Each changed concept gets a fresh `generated.at`, so it is
   unverified, and the `Changed concepts are human-verified` job in [`OKF Validate`](../../.github/workflows/okf-validate.yaml)
   fails.
2. The owner reviews and **signs off**: in chat or on GitHub, says it is verified, good to merge, or asks for it to be
   merged. No frontmatter editing.
3. The agent records it on the branch with [`verify.py stamp`](../../scripts/okf/verify.py):
   `uv run scripts/okf/verify.py stamp --actor gorlins --at <time of the sign-off>`. That adds
   `{ by: "human:gorlins", at: <time>, x-home-ops-via: pr }` to each changed concept, keeping the newest earlier
   human event below it as history. The agent commits it, the check goes green, and the PR can merge.
4. If a later push changes a concept again, its `generated.at` moves past the sign-off, the check fails again, and the
   owner's sign-off is needed again for that change. `verify.py stamp` refuses to stamp a concept with a sign-off older
   than its content.

Concepts a person wrote (`generated.by: human:...`) pass the check as they are. The owner can also run
`verify.py stamp` themselves on a branch.

`x-home-ops-via: pr` marks a sign-off given on a whole PR. An event without it is a closer review of one concept
(see "Explicit review" below). Both are human verification to OKF tools.

A sign-off keeps labels the reviewer could see. A decision marked `inferred` is signed off *as an inference*, and a
concept or record with `status: draft` *as a draft*. It doesn't make either confirmed or stable.

# What gets verified, and at what grain

Topic concepts mix facts and decisions. They deserve different checks:

- **Facts the repo shows** (an IP, a chart version): linked through `sources` (rule 2 in Conventions). Drift is caught
  by comparing with the config, not by a person re-reading prose.
- **Facts the repo doesn't show** (which disk is in which node): covered by the PR sign-off. If an agent isn't sure of one, it
  says so in the sentence ("unconfirmed:"), so the reviewer sees it in the diff.
- **Decisions, priorities and preferences**: only the owner can vouch for these, so they are the unit of explicit
  review. A [decision record](decision-records.md) is its own concept with its own `verified` list, and since it
  isn't edited after merge, its trust never goes stale. Older decisions still inline in a topic carry
  `**Confidence:** confirmed | inferred` per decision.

# How agents read trust

- **Treat `knowledge/` on `main` as verified, and act on it.** Don't audit trust as part of routine work: no
  `git blame`, no checking `verified` entries, before ordinary tasks.
- Check provenance only when it really matters: a decision looks likely to cause a major problem (data loss, a security
  gap, a costly rebuild) **and** is in doubt for another reason, for example the config contradicts it, it is marked
  `inferred`, or it looks out of date. Then look at its `verified` entries and, if needed, `git blame` and the PR that
  landed it, and ask the owner.
- Content on an unmerged branch or PR is unverified, including your own.
- What the owner says in chat or a PR wins over what a concept says. Correct the concept.

# Explicit review

Besides the PR sign-off, the owner may review one concept or decision closely, for example to confirm an `inferred`
decision. Agents record it only when the owner says so, never on their own judgement:

- Naming concepts ("verified: storage/storage-classes, networking/cilium"), or a PR comment whose entire text is
  `verified` or `confirmed` on a file, verifies that whole concept. A line comment whose entire text is `confirmed`
  confirms that one decision (set its confidence to `confirmed`).
- Add `{ by: "human:gorlins", at: <time of the statement, RFC 3339 UTC> }` (no `x-home-ops-via`) to its `verified`
  list. Don't change `generated`. Only if `generated.at` is no later than the statement; otherwise say it needs re-checking.
- If the owner asks for an edit and verification together, make the edit, bump `generated.at`, and use the same time.
- Make it its own commit, with a `**Verification**` entry in `log.md`.

# Keeping the timestamps honest

- Bump `generated.at` on every meaningful change, set to a time **no later than the commit**: a future
  `generated.at` would make every review look stale.
- Trivial edits (typos, formatting, link fixes) don't bump it (spec §5.2), so they don't undo a review.

# Decisions

- [Merge to main counts as verification](../decisions/2026-12-11-merge-to-main-counts-as-verification.md) (2026-12-11)
- [Verify decisions, not files](../decisions/2026-12-11-verify-decisions-not-files.md) (2026-12-11)
