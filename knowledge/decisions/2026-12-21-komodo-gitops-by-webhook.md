---
type: Decision
title: Komodo follows git by a GitHub webhook, with an hourly poll as fallback
description: "A GitHub push webhook runs the `gitops` Procedure through the Compose stacks' tunnel, which reaches only that Procedure's /listener path; the Procedure still runs hourly; the webhook secret moves to Parameter Store."
tags: [decision, docker, komodo, gitops, security]
status: stable
x-home-ops-decided: 2026-12-21
x-home-ops-confidence: confirmed
x-home-ops-supersedes: [2026-12-19-komodo-gitops-by-polling.md]
generated: { by: "process:claude-code", at: "2026-12-21T15:25:37Z" }
sources:
  - id: resources
    resource: ../../stacks/komodo.toml
  - id: route
    resource: ../../ansible/roles/komodo/templates/docker-compose.yaml
  - id: setup
    resource: ../../stacks/README.md
  - id: webhooks
    resource: https://github.com/moghtech/komodo/blob/main/docsite/docs/automate/webhooks.md
    title: Komodo webhooks
---

# Context and problem

Komodo followed `main` by polling: the `gitops` Procedure ran every 5 minutes, applied `stacks/komodo.toml` and
redeployed the Stacks whose files changed ([previous decision](2026-12-19-komodo-gitops-by-polling.md)). Webhooks had
been set aside because Komodo is LAN-only. The owner wants a push to land in seconds, as Flux's webhook does, and finds
polling every minute excessive. Komodo's UI must stay off the internet.

# Decision drivers

- Management interfaces are never public ([Exposure](../security/exposure.md)).
- Public services go only through a Cloudflare tunnel.
- A credential that works from the internet isn't committed ([Where secrets go](../security/secret-inventory.md)).

# Considered options

1. **Keep polling**, faster (every minute).
2. **A GitHub webhook through the Compose stacks' tunnel**, reaching only one listener path.
3. **A GitHub Actions job on a self-hosted runner** on the LAN that calls Komodo's API after a push.

# Outcome

**Option 2** (the owner, 2026-12-21; the agent proposed the fallback and the secret's move, for the owner to confirm in review). GitHub sends push events to `komodo-webhook.<domain>`, which the Compose stacks'
tunnel forwards to Traefik on the komodo host. Traefik serves that host name for one path only,
`/listener/github/procedure/gitops/main`, so the UI, API and every other listener get a 404. The tunnel's route repeats
the path restriction. The webhook targets the `gitops` Procedure rather than each Stack and the sync, so one webhook
covers everything and `komodo.toml` is applied before Stacks are redeployed, in that order.

The Procedure **keeps an hourly schedule** as a fallback. GitHub doesn't redeliver a failed webhook by itself, so a
push made while Komodo, the tunnel or Cloudflare was down would otherwise wait for the next push. An unchanged run
costs a git fetch.

`KOMODO_WEBHOOK_SECRET` now works from the internet, so it moves from SOPS to Parameter Store, with a new value; the
old one stays in git history and is no longer valid. A valid signature can only run the `gitops` Procedure, which
applies what is already on `main`. Komodo's per-resource `webhook_secret` would have to be committed in `komodo.toml`, so
the Core-wide secret is used, and the path restriction keeps the other resources' listeners unreachable.

Option 1 was rejected as wasteful for the owner's taste and still minutes behind. Option 3 needs a runner on the LAN
with a Komodo API key, a bigger and more powerful credential than a webhook secret.

# Consequences

- Good: a merge to `main` reaches the declared Stacks within seconds.
- Good: nothing of Komodo but one listener path faces the internet, and that path is set in git (Traefik's route).
- Bad: one more public host name. A forged or replayed signed request can only trigger a run of what's on `main`.
- Bad: the tunnel's route is set by hand in the Cloudflare dashboard until that tunnel's routes are in git
  ([Exposure](../security/exposure.md), finding 5). Traefik's route in git limits it either way.
- Bad: setup steps by hand (secret, tunnel route, GitHub webhook), listed in [`stacks/README.md`](../../stacks/README.md).

# Confirmation

A push to `main` starts a `gitops` run in Komodo within seconds, GitHub's webhook deliveries show success, and
`https://komodo-webhook.<domain>/` returns 404.
