---
type: Decision
title: Copy shared data into CephFS subvolumes, one directory at a time
description: Shared data outside subvolumes is copied into ordinary share subvolumes (rsync, check, delete source), at low priority; in-place legacy adoption is rejected.
tags: [decision, storage, ceph, cephfs]
status: stable
x-home-ops-decided: 2026-12-11
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-12T03:25:00Z" }
sources:
  - id: topic
    resource: ../storage/cephfs.md
  - id: mgr-volumes-legacy
    resource: https://github.com/ceph/ceph/blob/tentacle/src/pybind/mgr/volumes/fs/operations/versions/__init__.py
    title: mgr volumes module, legacy subvolume upgrade (Tentacle)
---

# Context and problem

Shared data partly lived in plain directories at the CephFS root instead of in `share` subvolumes, on a cluster close
to full. Moving files into an existing subvolume with `mv` doesn't work: CephFS refuses renames across a subvolume
boundary (`EXDEV`). So they have to be copied, or turned into subvolumes some other way.

# Considered options

1. Copy each directory into a new `share` subvolume, one at a time: rsync, check, delete the source.
2. Rename each directory to `/volumes/<group>/<name>` and let the mgr `volumes` module adopt it as a "legacy"
   subvolume, which it still upgrades for the old `ceph_volume_client`.
3. Leave the data as plain directories.

# Outcome

Option 1. The owner judged the data not too big to copy, and wants it done at lower priority. A copy ends in an
ordinary (v2) subvolume like every other.

- Option 2 is instant and needs no space, but the result is a v1 subvolume forever and relies on a compatibility path,
  not a documented workflow.
- Option 3 leaves the target layout unfinished.

# Consequences

- Each copy needs room for that directory twice until the source is deleted, so copies wait for free space and go one
  directory at a time.
- Consumers of each directory (SMB shares, backups) are repointed as it moves.
