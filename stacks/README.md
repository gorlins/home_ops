# Stacks

Each folder is a Docker Compose stack that Komodo deploys. [`komodo.toml`](komodo.toml) declares Komodo's Stacks and
the `gitops` Procedure, which applies the file and redeploys the Stacks whose files changed on `main`. A GitHub webhook
runs it on every push, and it runs hourly as well, in case a webhook was lost
([decision](../knowledge/decisions/2026-12-21-komodo-gitops-by-webhook.md)).

### Bootstrap (once)

1. In Komodo, create a Resource Sync named `home-ops`: linked repo `home_ops` (the Komodo Repo resource), resource path
   `stacks/komodo.toml`. The file declares the same sync, so it manages itself from then on.
2. Open its pending changes. A Stack set up by hand under another name shows up as a new one: rename the existing
   Stack to the name here first, or delete it after the new one is up.
3. Execute the sync. The `gitops` Procedure then keeps everything in step.

### The GitHub webhook (once)

Only Komodo's `/listener/github/procedure/gitops/main` path is public: Traefik on the komodo host serves it on the
host name `komodo-webhook.<domain>` and returns 404 for every other path there
([`ansible/roles/komodo`](../ansible/roles/komodo/templates/docker-compose.yaml)).

1. Generate a secret (`openssl rand -hex 32`) and store it in Parameter Store as the SecureString
   `/home-ops/komodo/KOMODO_WEBHOOK_SECRET`. Run `komodo.yml` so Core picks it up and Traefik gets the new route.
   Then delete the old `komodo_webhook_secret` from `ansible/inventory/host_vars/komodo.sops.yaml`; it is no longer read.
2. In the Cloudflare dashboard, on the Compose stacks' tunnel, add a public hostname `komodo-webhook.<domain>`
   with path `^/listener/github/procedure/gitops/main$` and service `https://komodo.<domain>` (the komodo host's
   Traefik; TLS is verified against that name, and Traefik routes on the public host name). Its routes aren't in git
   yet ([Exposure](../knowledge/security/exposure.md), finding 5).
3. In GitHub, under the repo's **Settings > Webhooks**, add a webhook: payload URL
   `https://komodo-webhook.<domain>/listener/github/procedure/gitops/main`, content type `application/json`, the secret
   from step 1, **Just the push event**. GitHub's first delivery is a `ping`, which starts nothing; check that the next push
   to `main` starts a `gitops` run in Komodo.

To rotate the secret, change it in Parameter Store and in the GitHub webhook, then run `komodo.yml`.

### Forcing an update

- One Stack, even if unchanged: its **Deploy** button.
- Everything, now: **Run** on the `gitops` Procedure.

A Stack still set up only in the UI (secrets in its environment) is redeployed by the Procedure when its files
change, but its config isn't in this file until those secrets have a home outside it.
