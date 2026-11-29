---
id: ADR-0001
title: Record homelab decisions as Markdown ADRs in this repo
status: accepted
date: 2026-11-29
tags: [meta, docs]
confidence: confirmed
---

# ADR-0001: Record homelab decisions as Markdown ADRs in this repo

## Context

The repo captures *what* is deployed but not *why*. Reasons lived in my head,
in commit messages, and in comments like `# Why is this installed over built in
talos coredns?`. Coming back after months, or having an AI agent help, means
re-deriving decisions from YAML.

## Decision

Keep a knowledge base in `docs/`: Markdown with YAML front matter, numbered
ADRs in `docs/decisions/`, plus an overview, inventory and open-questions list.
`AGENTS.md` at the repo root points coding agents at it.

## Alternatives considered

- **Wiki (GitHub wiki, Notion, Obsidian vault elsewhere)**: drifts away from the
  config, isn't reviewed in PRs, and agents working in the repo can't see it.
- **Comments in YAML only**: fine for local "why", but can't hold cross-cutting
  decisions (storage strategy, ingress strategy) or rejected alternatives.
- **Structured data (YAML/JSON knowledge graph)**: more machine-friendly but
  painful to write; front matter gets most of the benefit.

## Consequences

- Good: decisions are versioned with the config they explain and reviewed in the
  same PR; any Markdown tool can read them; agents get context for free.
- Cost: writing discipline. A stale doc can mislead, so ADRs are append-only
  and link to config instead of copying values.
- The repo may be public, so no secrets or sensitive personal details go here.
