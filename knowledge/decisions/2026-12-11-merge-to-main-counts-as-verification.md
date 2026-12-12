---
type: Decision
title: Merge to main counts as verification
description: Nothing agent-written merges without the owner's sign-off recorded as a verified event on the branch, enforced by CI; so everything on main is verified.
tags: [decision, okf, trust]
x-home-ops-decided: 2026-12-11
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-12T02:11:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T03:13:04Z", x-home-ops-via: pr }
sources:
  - id: guide
    resource: ../okf/trust.md
  - id: verify-script
    resource: ../../scripts/okf/verify.py
  - id: workflow
    resource: ../../.github/workflows/okf-validate.yaml
---

# Context and problem

Until this decision, a concept counted as human-reviewed only through a frontmatter `verified` entry, written by the
owner or by an agent the owner explicitly told, with a comment whose whole text was `verified`. Merging a PR, approving
it or saying "looks good" explicitly did not count. Any meaningful edit made the whole concept unverified again
(OKF spec §5.3).

That decayed fast. On 2026-11-30 the owner verified 15 concepts through PR comments. By 2026-12-11, 10 of them had been
edited, every time through a PR the owner read and merged, and none had been verified again; the validator flagged
each as `I204`. People don't routinely edit frontmatter to re-verify a long concept.

Yet every change to `knowledge/` reaches `main` through a PR the owner reads and merges. That is strong evidence of
review, and the old rule ignored it.

# Decision drivers

- Verification should follow how the owner actually works: reading diffs and merging.
- The owner should never have to edit frontmatter; agents do the bookkeeping.
- OKF tools only read frontmatter, so the record belongs there, not only in git.
- Agents shouldn't spend effort auditing trust on routine tasks.

# Considered options

1. Keep the old rule: only an explicit "verified" statement counts.
2. Derive acceptance from git only (`git blame` plus the PR that landed each line).
3. Stamp `verified` after merge, with a workflow that commits to `main`.
4. Record the owner's sign-off on the PR branch **before** merge, and have CI fail any PR that changes a concept
   without a current human `verified` event.

# Outcome

Option 4. When the owner signs off on a PR (says it is good to merge, verified, or asks for it to be merged, in chat or
on GitHub), the agent runs `scripts/okf/verify.py stamp`, which adds
`{ by: "human:<login>", at: <time of the sign-off>, x-home-ops-via: pr }` to every concept the PR changed. The
`Changed concepts are human-verified` job in `OKF Validate` fails while any changed concept lacks one. A push that
changes a concept after the sign-off needs a new one. Concepts a person wrote (`generated.by: human:...`) pass as they are.

So **everything on `main` is verified**, and agents treat it that way without auditing it. They check provenance only
for a decision that could cause a major problem and is in doubt for another reason.

Rejected: option 1 (verification decays, as measured above). Option 2 (OKF tools would still show nearly everything as
unverified). Option 3, which was this PR's first version: it records the merge after the fact, puts a bot commit on
`main` after every merge, and lets unverified content land in between.

# Consequences

- Good: verification no longer decays with routine edits, and is visible to OKF tools.
- Good: the stamp is part of the PR diff, reviewed like everything else, with an honest time; no bot commits on `main`.
- Bad: a knowledge PR needs one more round trip: the owner's sign-off, then the agent's stamp commit, before merge.
- Bad: a sign-off vouches for the diff as a whole, not for each line having been checked against reality.
- Neutral: the check blocks merges only if `main` requires it (branch protection); until then a red check is the signal.
- Neutral: labels the reviewer could see survive; `inferred` and `draft` stay as they are.

# Confirmation

`OKF Validate` is green on every merged PR that touches `knowledge/`.
