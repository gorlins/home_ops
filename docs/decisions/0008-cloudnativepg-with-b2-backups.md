---
id: ADR-0008
title: Postgres via CloudNativePG with barman-cloud backups to Backblaze B2
status: accepted
date: 2026-11-29
tags: [database, postgres, backup]
confidence: inferred
---

# ADR-0008: Postgres via CloudNativePG with backups to B2

## Context

Immich, Gitea and Authentik all need Postgres. Bundled Helm-chart databases are
hard to back up and upgrade consistently.

## Decision

Run one **CNPG `Cluster` per app** (`kubernetes/apps/<app>/postgres/`), 3
instances on `local-path`. Back up with the **barman-cloud plugin** to Backblaze B2
(`s3://…/cnpg`, gzip WAL, 30-day retention). The `cnpg-backup` Kustomize
component adds the `ObjectStore` and credentials to any namespace that includes it.

## Alternatives considered

- **Chart-bundled Postgres (Bitnami subcharts)**: no PITR, upgrades differ per chart.
- **One shared Postgres for all apps**: fewer pods, but one blast radius, and
  every app is tied to the same major version. _(inferred)_
- **Longhorn-backed CNPG**: `cnpg-longhorn` StorageClass exists but is commented out.

## Consequences

- Good: point-in-time recovery off-site; same runbook for every app.
- Follow-up: **test a restore.** A backup you haven't restored isn't a backup.
  Record the date of the last restore test here.
