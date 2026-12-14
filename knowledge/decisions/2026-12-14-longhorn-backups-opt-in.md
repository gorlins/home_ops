---
type: Decision
title: Longhorn backs up only volumes that opt in
description: Only Longhorn volumes labelled into the backup recurring-job group go to B2; the monthly system backup keeps Longhorn's resources but no volume data; local snapshots still cover every volume.
tags: [decision, storage, longhorn, backup]
status: stable
x-home-ops-decided: 2026-12-14
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-14T22:40:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-14T22:41:48Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../storage/storage-classes.md
  - id: jobs
    resource: ../../kubernetes/apps/longhorn-system/longhorn/jobs.yaml
---

# Context and problem

The Talos cluster's Longhorn had a `backup` recurring job limited to the `backup` group, which looked opt-in. But the
`monthly-system-backup` job ran a Longhorn system backup with `volume-backup-policy: if-not-present`. That policy
backs up every volume whose last backup is out of date, ignoring recurring-job groups, so every Longhorn volume with
new data went to B2 each month. The owner wants only the volumes they choose backed up off the cluster.

# Considered options

1. Keep the system backup, with `volume-backup-policy: disabled`; volume data comes only from the `backup` group.
2. Drop the system backup job entirely.
3. Keep `if-not-present` and accept that every volume goes to B2.

# Outcome

Option 1. A system backup without volume data is small and still holds what a restore needs to rebuild Longhorn
(volumes, settings, recurring jobs), and it can point at the opt-in volume backups. Option 2 loses that. Option 3 is
what the owner rejected: it fills B2 with data that can be rebuilt.

Snapshots stay on the `default` group, which Longhorn gives every volume that has no recurring-job label. They stay on
the cluster's own disks, so they don't count as backups.

# Consequences

- Good: B2 holds only volumes someone chose, plus Longhorn's own resources.
- Bad: a volume that isn't labelled has no copy off the cluster. Losing its replicas loses it.
- Bad: a volume labelled into `backup` leaves `default`, so it needs the `default` label too to keep daily snapshots.

# Confirmation

No RecurringJob in `jobs.yaml` uses `volume-backup-policy` other than `disabled`, and only the `backup` group has a
`backup` task.
