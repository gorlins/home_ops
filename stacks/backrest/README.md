# Backrest

[Backrest](https://github.com/garethgeorge/backrest) (restic with a web UI) on the NAS, `omv`, backing CephFS up to
Backblaze B2. Why it runs here and like this:
[decision](../../knowledge/decisions/2026-12-18-backrest-komodo-stack-with-its-own-mounts.md).

| Piece | Where it is set |
|-------|-----------------|
| The container | [`compose.yaml`](compose.yaml), deployed by Komodo to the `omv` server |
| HTTPS | The host's Traefik ([`stacks/traefik`](../traefik)), by the labels in `compose.yaml` |
| What it can read | Read-only CephFS mounts under `/mnt/backup`, as `client.backup` ([`host_vars/omv.yaml`](../../ansible/inventory/host_vars/omv.yaml), [`cephfs_client`](../../ansible/roles/cephfs_client)) |
| The B2 key | AWS Parameter Store, written to `/etc/backrest/secrets` by the [`backrest`](../../ansible/roles/backrest) role |
| Plans, repositories, schedules, retention, UI users | Backrest's UI, kept in `config/` on the CephFS subvolume `apps/backrest` (mounted at `/var/mnt/backrest`) |

## One-time setup

1. **Docker on OMV:** in OMV's UI, install omv-extras, then the compose plugin, and install Docker from it.
2. **Backrest's own subvolume:** create `backrest` in the `apps` group (dashboard), add its path to `client.omv`'s
   caps (rw), and put the path in `host_vars/omv.yaml` (Docker creates the `config`, `data` and `cache` folders).
3. **The cephx user:** create `client.backup` on a Proxmox node with read-only caps on the `share` and `apps`
   subvolume groups (the command is in the `cephfs_client` role's
   [tasks](../../ansible/roles/cephfs_client/tasks/main.yml); the role prints it if the user is missing).
4. **The B2 key:** make an application key in B2 limited to the backup bucket, and enter its ID and key in the AWS
   console as SecureString parameters `/home-ops/omv/B2_KEY_ID` and `/home-ops/omv/B2_APPLICATION_KEY`.
5. **Ansible**, with an AWS session for Parameter Store:
   ```bash
   ansible-playbook ansible/playbooks/vms.yml --limit omv      # mounts /mnt/backup/*, writes the B2 key
   ansible-playbook ansible/playbooks/komodo.yml --limit omv   # Komodo Periphery on omv
   ```
6. **Komodo:** create a Stack on server `omv` from this repo, run directory `stacks/backrest`, and deploy it.
7. **Backrest** (`https://backrest.<domain>`, through the host's Traefik: set it up first ([`stacks/traefik`](../traefik/README.md)) and add a
   LAN DNS record for `backrest` pointing at omv): create the admin user, then add the repository:
   - URI: `s3:https://s3.<region>.backblazeb2.com/<bucket>/<path>` (restic recommends B2's S3 API over its native
     B2 backend)
   - Env: `AWS_ACCESS_KEY_ID=${file:/secrets/b2-key-id}` and
     `AWS_SECRET_ACCESS_KEY=${file:/secrets/b2-application-key}` (Backrest reads `${file:...}` when it runs restic,
     so the key never enters its config)
   - Password: the existing repository's restic password, if adding the old repo; otherwise a new one. Keep it backed
     up offline: without it the backups can't be read.
8. **Plans:** pick paths under `/mnt/backup/share/...` and `/mnt/backup/apps/...`. Back up databases from the app's own
   dumps (e.g. Paperless's exporter), not their live data directories.

## Restore

The source mounts are read-only, so Backrest can't restore in place. Download files or folders from a snapshot in the
UI, or restore into `/tmp` in the container and copy from there. For a large restore, add a writable bind mount to the
stack for the duration.
