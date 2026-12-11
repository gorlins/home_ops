---
type: Guide
title: Conventions for this knowledge bundle
description: How the bundle is organised, how to record a decision, and how to mark content as reviewed.
tags: [meta, docs]
generated: { by: "process:claude-code", at: "2026-12-11T14:30:00Z" }
sources:
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Conventions

This directory is an [Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format)
(OKF) v0.3 bundle. The YAML in the rest of the repo says *what* is deployed.
This bundle says *why*.

The rules below are in force. Proposed changes to them (merge as verification, per-decision verification,
immutable decision records) are drafts in [OKF practice](okf/index.md) until adopted.

## Layout

- One directory per theme (`hardware/`, `clusters/`, `networking/`, ...). Each has an `index.md` listing its concepts.
- One concept file per topic. A topic holds its current state **and** the decisions behind it.
- `log.md` at the root records meaningful changes, newest first.
- `index.md` at the root carries `okf_version` and lists every concept.

## Concept frontmatter

```yaml
---
type: Platform Component      # required; free string
title: Cilium
description: One line, used in indexes and search.
tags: [network, cni]
status: stable                # draft | stable | deprecated (omit = stable)
generated: { by: "human:gorlins", at: "2026-11-30T10:00:00Z" }   # last meaningful content change
verified:  { by: "human:gorlins", at: "2026-11-30T10:05:00Z" }   # owner reviewed it
sources:                      # config this knowledge is derived from
  - id: cilium-values
    resource: ../kubernetes/apps/kube-system/cilium/app/helmrelease.yaml
---
```

**Trust.** Content written by an agent gets `generated.by: "process:claude-code"`
and no `verified` entry, so OKF tools show it as *unverified*. It's fine to merge
unverified content: the metadata says how far to trust it.

To mark a concept *human-reviewed*, either add `verified: { by: "human:gorlins", at: <now> }`
yourself, or tell an agent which concepts you've verified. Either works:

- in chat or a PR comment, naming them: "verified: storage/storage-classes, networking/cilium"
- as a PR review comment on the whole file (GitHub's file-level comment) whose text is just `verified` or `confirmed`,
  or a comment saying just `verified` on any line of the file

The agent then adds that entry with `at` set to the time you said it.

Change `generated.at` whenever the content meaningfully changes. A review older than
the content no longer counts, so a changed concept needs verifying again.

### Verification on request (for agents)

- Add `verified` only for concepts the owner explicitly marks as verified. That means one of:
  - naming them ("verified: <concept>, ...")
  - a file-level PR review comment from the owner's account whose entire text is `verified` or `confirmed`
  - a line comment whose entire text is `verified`

  Any case, with optional trailing punctuation. Each verifies the whole file. A line comment saying just `confirmed`
  confirms that one decision (set its `Confidence` to confirmed), not the file. Never infer verification from
  PR approval, "looks good", or a comment with any other text.
- Use `by: "human:gorlins"` and `at` = the time of the owner's statement (for a PR comment, its
  `created_at`), as an RFC 3339 UTC date-time.
- Only verify a concept if its `generated.at` is no later than that time. If it changed after the
  owner's statement, don't add the entry. Say which concepts need re-checking instead.
- If the concept already has a `verified` entry, replace it with the new one. Don't change `generated`.
- If the owner asks for an edit and verification together (e.g. "relabel them and treat them as verified"),
  make the edit, bump `generated.at`, and set `verified.at` to the same time.
- Make it its own commit and add a `**Verification**` entry to `log.md` listing the concepts.

## Recording decisions

Decisions live in the concept they affect, under a `# Decisions` heading. Each one
is a `##` subsection:

```markdown
## Use Cilium instead of MetalLB for LoadBalancer IPs

- **Decided:** 2025-xx (approx) · **Confidence:** confirmed | inferred

**Why:** ...
**Alternatives:** ...
**Trade-offs:** ...
```

When a decision changes, edit it in place and keep the old reasoning in a
`**Previously:**` line (what was chosen before and why it was dropped). Add a
`log.md` entry. When a decision is big enough to need its own page, create a
concept for it and link to it from the topic.

`Confidence: inferred` means it was reconstructed from the repo, not stated by the owner.

## Rules

1. **No secrets.** The repo is public. Secrets stay in `*.sops.yaml` / `*.enc.yaml`.
2. **Link to config, don't copy it.** List the files a concept describes in `sources`
   and link them from the body, so drift is easy to spot. Use relative paths to files in this repo
   (for example `../../talos/talconfig.yaml`), not GitHub URLs, so links work on any branch and offline.
3. **Higher level only.** Details that concern one piece of code (bug notes, upstream links, workaround `TODO`s)
   go in comments beside that code. Concepts hold cross-cutting decisions, priorities and preferences, and point
   to the code. See "Where documentation goes" in [`AGENTS.md`](../AGENTS.md).
4. **Validate** with the OKF reference validator, fetched at a pinned commit (needs PyYAML):
   `scripts/okf/validate.sh` (runs `validate.py knowledge/ --strict`). CI runs the same check on every PR that touches `knowledge/`.
5. **Everything here is public, and so are PRs, commit messages and review comments.** The test is whether writing it
   down **raises the risk**. Anything a reader could work out from the repo itself (config, history) may be written here,
   weaknesses included: anyone else can find it too, and recording it helps get it fixed. Keep private anything that reveals
   **live state the repo doesn't show**: which ports are actually forwarded, actual token scopes and permissions, firewall and
   inter-VLAN rules, firmware versions and patch state, confirmed exploitability, personal details, and where keys and secrets are backed up
   or stored outside the repo (including which password manager or service holds them; write "backed up offline").
   A service the repo's config integrates with (an External Secrets provider, say) may be named, since the config shows it.
   Hardware models (servers, CPUs, NICs, switches, the gateway) are fine to record: they change slowly and help with planning,
   for example around x86-64-v2 vs v3. Leave out fast-changing details that don't help planning.
   Track those in **draft GitHub security advisories** on this repo (Security → Advisories). Drafts are visible only to
   the owner and invited collaborators. Never publish them. Close one when its gap is fixed, and document the resulting control here.
   See [Exposure and threat model](security/exposure.md).

# Decisions

## Keep homelab knowledge as an OKF bundle in this repo

- **Decided:** 2026-11-30 · **Confidence:** confirmed

**Why:** Reasons lived in my head, commit messages and comments. Keeping them next to
the config means they are versioned with it, reviewed in the same PR, and visible to
coding agents. OKF is plain Markdown with a small, open spec, so any tool can read it.

**Alternatives:** A wiki or Notion page drifts from the config and isn't reviewed.
YAML comments can't hold cross-cutting decisions. Numbered ADRs (the first draft of
this bundle) order decisions by time rather than by topic, and scatter one topic
across many files.

**Trade-offs:** It takes discipline to keep up to date.
