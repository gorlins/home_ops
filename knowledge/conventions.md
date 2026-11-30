---
type: Guide
title: Conventions for this knowledge bundle
description: How the bundle is organised, how to record a decision, and how to mark content as reviewed.
tags: [meta, docs]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Conventions

This directory is an [Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format)
(OKF) v0.3 bundle. The YAML in the rest of the repo says *what* is deployed.
This bundle says *why*.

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
and no `verified` entry, so OKF tools show it as *unverified*. Once you've reviewed
a concept, add `verified: { by: "human:gorlins", at: <now> }`. That makes it
*human-reviewed*. Change `generated.at` whenever the content meaningfully changes:
a review older than the content no longer counts.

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

1. **No secrets.** The repo may be public. Secrets stay in `*.sops.yaml` / `*.enc.yaml`.
2. **Link to config, don't copy it.** List the files a concept describes in `sources`
   and link them from the body, so drift is easy to spot. Use relative paths to files in this repo
   (for example `../../talos/talconfig.yaml`), not GitHub URLs, so links work on any branch and offline.
3. **Validate** with the OKF reference validator, fetched at a pinned commit (needs PyYAML):
   `scripts/okf/validate.sh` (runs `validate.py knowledge/ --strict`). CI runs the same check on every PR that touches `knowledge/`.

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
