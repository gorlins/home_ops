---
type: Decision
title: Merge to main counts as verification
description: Content on main is accepted by whoever landed it; a workflow stamps it into verified frontmatter, and git keeps it per line.
tags: [decision, okf, trust]
x-home-ops-decided: 2026-12-11
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-11T14:50:00Z" }
sources:
  - id: guide
    resource: ../okf/trust.md
  - id: stamp-workflow
    resource: ../../.github/workflows/okf-stamp-merge.yaml
---

# Context and problem

Until this decision, a concept counted as human-reviewed only through a frontmatter `verified` entry, written by the
owner or by an agent the owner explicitly told. Merging a PR explicitly did not count. Any meaningful edit made the
whole concept unverified again (OKF spec §5.3).

That decayed fast. On 2026-11-30 the owner verified 15 concepts through PR comments. By 2026-12-11, 10 of them had been
edited, every time through a PR the owner read and merged, and none had been verified again; the validator flagged
each as `I204`. Only the 5 untouched concepts still counted as reviewed. People don't routinely edit frontmatter to
re-verify a long concept, so the field stops meaning anything.

Yet every change to `knowledge/` reaches `main` through a PR a person merges, or a commit a person pushes. That is
strong evidence of review, and the old rule ignored it.

# Decision drivers

- Verification should follow how the owner actually works: reading diffs and merging.
- OKF tools only read frontmatter; agents in this repo also have git.
- Agents shouldn't spend effort auditing trust on routine tasks.

# Considered options

1. Keep the old rule: only explicit `verified` entries count.
2. Derive acceptance from git only (`git blame` plus the PR that landed each line).
3. Stamp `verified` into frontmatter after each merge, with a workflow.
4. Both 2 and 3.

# Outcome

Option 4. **Anything on `main` is accepted.** It doesn't matter who wrote it; what matters is that a person landed it
on `main`. git records that per line. In addition, the `OKF Stamp Merge` workflow writes
`{ by: "human:<login>", at: <landed>, x-home-ops-via: merge }` into each concept a person's push changed, so OKF tools
see it too. Bot pushes are skipped. Explicit review stays available and is recorded without `x-home-ops-via`.

Agents treat `main` as accepted and don't audit it routinely; they check provenance only for a decision that could cause
a major problem and is in doubt for another reason.

Rejected: option 1 (verification decays, as measured above). Option 2 alone (OKF tools would still show nearly everything
as unverified). Option 3 alone (file-grained, so it can't tell which paragraph changed; git can). Stamping in the PR before
merge was also rejected: the time would be a guess, and the entry would exist before a person acted.

# Consequences

- Good: trust no longer decays with routine edits, and OKF tools show merged concepts as human-reviewed.
- Good: `x-home-ops-via: merge` keeps "landed by a person" distinguishable from "explicitly reviewed".
- Bad: a bot commit lands on `main` after each merge that touches `knowledge/`.
- Bad: a merge vouches for the diff as a whole, not for each line having been checked against reality.
- Neutral: labels the reviewer could see survive the merge; `inferred` and `draft` stay as they are.

# Confirmation

After a merge that touches `knowledge/`, the changed concepts carry a current merge stamp, and
`scripts/okf/validate.sh` reports no `I204` for them.
