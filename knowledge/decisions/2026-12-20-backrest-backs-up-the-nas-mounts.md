---
type: Decision
title: Backrest backs up the NAS's own mounts, chosen in its compose file
description: "Backrest stays a Komodo stack on omv, but reads the CephFS mounts omv already has (bind-mounted read-only, one per source in stacks/backrest/compose.yaml) instead of whole subvolume groups under its own cephx user."
tags: [decision, storage, cephfs, backup, docker, komodo]
status: stable
x-home-ops-decided: 2026-12-20
x-home-ops-confidence: confirmed
x-home-ops-supersedes: [2026-12-18-backrest-komodo-stack-with-its-own-mounts.md]
generated: { by: "process:claude-code", at: "2026-12-20T13:30:49Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T13:36:38Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../storage/cephfs.md
  - id: stack
    resource: ../../stacks/backrest/compose.yaml
---

# Context and problem

[The previous record](2026-12-18-backrest-komodo-stack-with-its-own-mounts.md) had Backrest read the whole `share` and `apps` subvolume groups read-only through its
own mounts as `client.backup`, so what is backed up would not depend on what OMV shares. Before that was set up, the
owner chose to simplify for now: one cephx user less, and no group-wide mounts that break the
[one subvolume per mount](2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md) rule.

# Considered options

1. **Own read-only group mounts** as `client.backup` (the previous record).
2. **The NAS's own mounts**, bind-mounted into the container read-only, each source listed in the compose file.

# Outcome

**Option 2** (the owner, 2026-12-20). Backrest still runs on `omv` as a Komodo stack; that part of the previous record
stands.

- What is backed up is still chosen apart from what OMV shares: by which host mounts the compose file binds in,
  not by OMV's shares or SMB users.
- A new source is two changes: its mount in `host_vars/omv.yaml`, and a bind mount in the stack.
- Revisit a separate key if backups need data the NAS shouldn't otherwise mount.

# Consequences

- Good: no extra cephx user or group-wide mounts; every mount on the NAS is a subvolume.
- Good: one cephx key per host. The container never sees a key: it gets read-only bind mounts, so it can't write to
  the sources even though `client.omv` can.
