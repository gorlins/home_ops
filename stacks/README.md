# Stacks

Each folder is a Docker Compose stack that Komodo deploys. [`komodo.toml`](komodo.toml) declares Komodo's Stacks and
the `gitops` Procedure, which every 5 minutes applies the file and redeploys the Stacks whose files changed on `main`
([decision](../knowledge/decisions/2026-12-19-komodo-gitops-by-polling.md)).

### Bootstrap (once)

1. In Komodo, create a Resource Sync named `home-ops`: linked repo `home_ops` (the Komodo Repo resource), resource path
   `stacks/komodo.toml`. The file declares the same sync, so it manages itself from then on.
2. Open its pending changes. A Stack set up by hand under another name shows up as a new one: rename the existing
   Stack to the name here first, or delete it after the new one is up.
3. Execute the sync. The `gitops` Procedure then keeps everything in step.

### Forcing an update

- One Stack, even if unchanged: its **Deploy** button.
- Everything, now: **Run** on the `gitops` Procedure.

A Stack still set up only in the UI (secrets in its environment) is redeployed by the Procedure when its files
change, but its config isn't in this file until those secrets have a home outside it.
