---
type: Platform Component
title: Postgres
description: A CloudNativePG cluster per app, with barman-cloud WAL and base backups to Backblaze B2.
tags: [database, postgres, backup, cnpg]
generated: { by: "process:claude-code", at: "2026-11-30T01:00:00Z" }
sources:
  - id: cnpg-backup
    resource: https://github.com/gorlins/home_ops/tree/main/kubernetes/components/cnpg-backup
  - id: cnpg-objectstore
    resource: https://github.com/gorlins/home_ops/blob/main/kubernetes/components/cnpg-backup/backblaze/object_store.yaml
  - id: notes
    resource: https://github.com/gorlins/home_ops/blob/main/NOTES.md
---

# Current state

- Immich, Gitea and Authentik each have their own CloudNativePG `Cluster` (`kubernetes/apps/<app>/postgres/`) on `local-path`.
- Backups use the **barman-cloud plugin**, writing to `s3://…/cnpg` on Backblaze B2 with gzip WAL and 30-day retention.
- The `cnpg-backup` Kustomize component adds the `ObjectStore` and credentials to any namespace that includes it.
- Runbooks (status, replacing a broken replica) are in [`NOTES.md`](https://github.com/gorlins/home_ops/blob/main/NOTES.md).
- `cnpg-system/cluster-example` is still deployed. See [open questions](../open-questions.md).

# Decisions

## One CloudNativePG cluster per app

- **Confidence:** inferred

**Why:** Each app's database has its own failure domain and its own Postgres major version,
and the backup and restore runbook is the same for all of them.

**Alternatives:** Postgres bundled with each Helm chart has no point-in-time recovery, and upgrades differ per chart.
One shared Postgres for all apps means one failure takes down every app.

**Trade-offs:** More pods. **A restore hasn't been tested**, as far as the repo shows. Record the date of the last restore test here.
