# paperless

[Paperless-ngx](https://docs.paperless-ngx.com/) v3 deployed with the bjw-s
`app-template` chart, replacing `stacks/paperless/docker-compose.yml`.

- **Database:** CNPG cluster `paperless-postgres` (3 instances, nightly
  barman backups to Backblaze, same as gitea/immich). Credentials come from the
  generated `paperless-postgres-app` secret.
- **Broker:** Valkey as a second controller (`paperless-valkey` service), no
  persistence: it only holds the task queue.
- **Storage (ceph-rbd, RWO):** `paperless-data` (5Gi, index/classifier) and
  `paperless-media` (50Gi, documents; `export/` subPath for `document_exporter`).
  `consume` is an emptyDir; use the web UI, API or mail to ingest, or swap it
  for an NFS/SMB volume to get a scanner drop folder.
- **Access:** `https://paperless.${SECRET_DOMAIN}` on `envoy-internal` only.
  Change the route's parentRef to `envoy-external` to expose it publicly.
- **Secret:** `PAPERLESS_SECRET_KEY` in `app/secret.sops.yaml` (randomly generated).

## First login

```bash
kubectl -n paperless exec -it deploy/paperless -- python3 manage.py createsuperuser
```

## Migrating from the docker stack

The old stack runs v2. v3 only upgrades from v2.20.15, so the cleanest path is
an export/import rather than moving the DB:

```bash
# on the docker host (old stack)
docker compose exec webserver document_exporter ../export
# copy the export dir into the new pod, then
kubectl -n paperless cp ./export paperless/<pod>:/usr/src/paperless/export/
kubectl -n paperless exec -it deploy/paperless -- document_importer ../export
```

Stop the old stack (and its `paperless.<domain>` Traefik route) once the import
is verified.
