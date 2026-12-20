# Backrest

Why it runs here and like this: [decision](../../knowledge/decisions/2026-12-20-backrest-backs-up-the-nas-mounts.md).
Plans, repositories and users are set in Backrest's UI.

## One-time setup

1. In OMV's UI, install omv-extras, then the compose plugin, and Docker from it.
2. Create the `backrest` subvolume in the `apps` group, give `client.omv` rw on it, and uncomment its mount in
   `host_vars/omv.yaml`.
3. Make a B2 application key limited to the backup bucket and store it in Parameter Store under the names in the
   `backrest` role's defaults.
4. Run `vms.yml` and `komodo.yml` with `--limit omv`; Komodo deploys the Stack from
   [`stacks/komodo.toml`](../komodo.toml).
5. In Backrest, add the repository:
   - URI `s3:https://s3.<region>.backblazeb2.com/<bucket>/<path>` (restic recommends B2's S3 API over its B2 backend)
   - Env `AWS_ACCESS_KEY_ID=${file:/secrets/b2-key-id}`, `AWS_SECRET_ACCESS_KEY=${file:/secrets/b2-application-key}`,
     so the key never enters Backrest's config
   - The restic password, backed up offline: without it the backups can't be read.
6. Back up databases from their apps' own dumps (e.g. Paperless's exporter), not their live data directories.

## Restore

The sources are read-only, so Backrest can't restore in place: download from a snapshot in the UI, or restore into
`/tmp` in the container. For a large restore, add a writable bind mount to the stack for the duration.
