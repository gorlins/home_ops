---
type: Guide
title: Conventions for this knowledge bundle
description: How the bundle is organised, concept frontmatter, and the rules every concept follows; trust and decisions are in okf/.
tags: [meta, docs]
generated: { by: "process:claude-code", at: "2026-12-12T05:22:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-12T03:13:04Z", x-home-ops-via: pr }
sources:
  - id: okf-spec
    resource: https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md
    title: Open Knowledge Format specification v0.3
---

# Conventions

This directory is an [Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format)
(OKF) v0.3 bundle. The YAML in the rest of the repo says *what* is deployed.
This bundle says *why*.

Two topics have their own pages in [OKF practice](okf/index.md): [Trust and verification](okf/trust.md)
(recording the owner's sign-off before merge, and how agents read trust) and [Recording decisions](okf/decision-records.md)
(immutable decision records and the [live index of current decisions](decisions/index.md)).

## Layout

- One directory per theme (`hardware/`, `clusters/`, `networking/`, ...). Each has an `index.md` listing its concepts.
- One concept file per topic. A topic holds its current state and links the decisions behind it.
- `decisions/` holds one record per decision, and `decisions/index.md` lists the current ones.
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
verified:                     # the owner's sign-off, recorded before merge; see okf/trust.md
  - { by: "human:gorlins", at: "2026-11-30T10:05:00Z", x-home-ops-via: pr }
sources:                      # config this knowledge is derived from
  - id: cilium-values
    resource: ../kubernetes/apps/kube-system/cilium/helmrelease.yaml
---
```

**Trust** and **decisions** are covered in [Trust and verification](okf/trust.md) and
[Recording decisions](okf/decision-records.md). In short: agent-written content gets `generated.by: "process:claude-code"`;
nothing merges until the owner's sign-off is recorded as a `verified` event (CI checks it), so everything on `main` is verified; bump `generated.at` on every meaningful change; new decisions are records
in `decisions/`.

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
across many files. **Later:** dated decision records were adopted after all, with topics and a live index as the
entry point, which answers that objection ([Record decisions as immutable records](decisions/2026-12-11-immutable-decision-records.md)).

**Trade-offs:** It takes discipline to keep up to date.
