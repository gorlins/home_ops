---
type: Decision
title: Ansible deploys Traefik on the Komodo host
description: "On the komodo host, the traefik role runs stacks/traefik itself instead of Komodo, because Komodo's own UI is behind that Traefik; every other Docker host keeps the Komodo Stack."
tags: [decision, networking, docker, komodo, ansible]
status: stable
x-home-ops-decided: 2026-12-19
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-19T00:46:29Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-19T00:49:52Z", x-home-ops-via: pr }
sources:
  - id: role
    resource: ../../ansible/roles/traefik
  - id: play
    resource: ../../ansible/playbooks/komodo.yml
---

# Context and problem

[Traefik on each Docker host](2026-12-18-traefik-on-each-docker-host.md) has Komodo deploy `stacks/traefik` on every
host, and assumed Komodo could redeploy a broken Traefik on its own host through Core's local Periphery. It can't in
practice: Core's UI is reachable only through that Traefik, so once it stopped (when the private repo's Traefik was
removed), there was no UI left to deploy it from.

This record changes only how Traefik is deployed on the komodo host; the rest of that record stands.

# Considered options

1. **Ansible runs `stacks/traefik` on the komodo host**, from the same files.
2. **Traefik inside Komodo Core's compose project.**
3. **Publish Core's port** as a fallback, and keep the Komodo Stack.
4. **Ansible deploys Traefik on every host** (reverse the Komodo split).

# Outcome

**Option 1** (the owner, 2026-12-19). Ansible already deploys Core on that host, so Traefik comes up with it and
doesn't depend on Komodo. The stack stays one definition in git.

Why not the others: 2 would be a second copy of the stack's definition; 3 leaves a plain-HTTP login on the LAN and
still needs a manual step to recover; 4 gives up Komodo on hosts where the loop doesn't exist.

# Consequences

- Good: the komodo host recovers with one playbook run.
- Bad: on that host a change to the stack takes a playbook run, not a Komodo redeploy.

# Confirmation

`komodo.<domain>` is served after `komodo.yml --limit komodo`, with no Traefik Stack in Komodo for that host.
