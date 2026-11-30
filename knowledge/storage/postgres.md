---
type: Platform Component
title: Postgres
description: A CloudNativePG cluster per app, with barman-cloud WAL and base backups to Backblaze B2.
tags: [database, postgres, backup, cnpg]
generated: { by: "process:claude-code", at: "2026-11-30T03:30:00Z" }
verified: { by: "human:gorlins", at: "2026-11-30T03:34:37Z" }
sources:
  - id: cnpg-backup
    resource: ../../kubernetes/components/cnpg-backup
  - id: cnpg-objectstore
    resource: ../../kubernetes/components/cnpg-backup/backblaze/object_store.yaml
  - id: notes
    resource: ../../NOTES.md
---

# Current state

- CloudNativePG provides the database for any Kubernetes app that needs one: a `Cluster` per app (`kubernetes/apps/<app>/postgres/`) on `local-path`.
- Backups use the **barman-cloud plugin**, writing to `s3://…/cnpg` on Backblaze B2 with gzip WAL and 30-day retention.
- The `cnpg-backup` Kustomize component adds the `ObjectStore` and credentials to any namespace that includes it.
- Runbooks (status, replacing a broken replica) are in [`NOTES.md`](../../NOTES.md).
- `cnpg-system/cluster-example` is still deployed. See [open questions](../open-questions.md).

# Decisions

## One CloudNativePG cluster per app

- **Confidence:** confirmed

**Why:** Each app's database has its own failure domain and its own Postgres major version,
and the backup and restore runbook is the same for all of them.

**Alternatives:** Postgres bundled with each Helm chart has no point-in-time recovery, and upgrades differ per chart.
One shared Postgres for all apps means one failure takes down every app.

**Trade-offs:** More pods. **A restore hasn't been tested**, as far as the repo shows. Record the date of the last restore test here.
