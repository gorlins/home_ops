# Backrest

Why it runs here and like this: [decision](../../knowledge/decisions/2026-12-20-backrest-backs-up-the-nas-mounts.md).
Plans, repositories and users are set in Backrest's UI.

## One-time setup

1. In OMV's UI, install omv-extras, then the compose plugin, and Docker from it.
2. Create the `backrest` subvolume in the `apps` group, give `client.omv` rw on it,
   and put its path in the `/var/mnt/backrest` mount in `host_vars/omv.yaml`.
3. Make a B2 application key limited to the backup bucket, and set the bucket's lifecycle to "Keep only the last
   version" (restic's s3 backend only hides deleted files, so B2 would otherwise keep them). Store restic's
   environment in Parameter Store as SecureStrings under `/home-ops/restic/`, one per variable:
   `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` (the key's ID and secret) and `RESTIC_PASSWORD` (also backed up
   offline: without it the backups can't be read).
4. Run `hosts.yml` and then `komodo.yml` with `--limit omv` (or `site.yml`); Komodo deploys the Stack from
   [`stacks/komodo.toml`](../komodo.toml).
5. In Backrest, add the repository:
   - URI `s3:https://s3.<region>.backblazeb2.com/<bucket>/<path>`: B2's S3-compatible API, not restic's native `b2:`
     backend, which [restic recommends against](https://restic.readthedocs.io/en/stable/030_preparing_a_new_repo.html#backblaze-b2)
     because of error-handling issues in the B2 library it uses. So restic reads the key under its S3 names,
     `AWS_*`.
   - No env and no password: restic gets both from the container's environment.
6. Back up databases from their apps' own dumps (e.g. Paperless's exporter), not their live data directories.

## Restore

The sources are read-only, so Backrest can't restore in place: download from a snapshot in the UI, or restore into
`/tmp` in the container. For a large restore, add a writable bind mount to the stack for the duration.
