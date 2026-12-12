---
type: Decision
title: One Flux Kustomization per app, shared settings set once
description: The Talos cluster keeps one Flux Kustomization per app (ks.yaml beside the app's manifests); settings every app shares are patched in once by cluster-apps; everything else stays at Flux's defaults.
tags: [decision, gitops, flux, layout]
status: stable
x-home-ops-decided: 2026-12-12
x-home-ops-confidence: confirmed
generated: { by: "process:claude-code", at: "2026-12-12T05:22:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-12T05:32:28Z" }
  - { by: "human:gorlins", at: "2026-12-12T05:33:56Z", x-home-ops-via: pr }
sources:
  - id: topic
    resource: ../gitops/flux.md
  - id: cluster-apps
    resource: ../../kubernetes/flux/cluster/ks.yaml
---

# Context and problem

The Talos cluster's layout came from onedr0p/cluster-template. Every app had a Flux Kustomization (`ks.yaml`) that
repeated the same settings: SOPS decryption with a `secretRef` (although kustomize-controller already had a global
key), `cluster-secrets` substitution, `retryInterval`, `timeout` and `wait: false`. 17 of the 42 HelmReleases repeated
the same remediation block, and the rest had none. Two layouts were mixed: `ks.yaml` + `app/` with an OCIRepository,
and a flat folder with a HelmRepository. Three network apps had no `kustomization.yaml`, so they applied their own `ks.yaml`. `cluster-meta` built an
empty folder. The owner wanted the config as close to defaults as possible, and asked whether one Flux Kustomization
per app is better than one for everything.

# Decision drivers

- Keep each file to what is deliberate for that app.
- Ordering: CRDs must exist before the objects that use them. A Kustomization fails its dry run, and applies nothing,
  if any object's kind is unknown.
- A broken manifest or secret in one app shouldn't stop the others from reconciling.

# Considered options

1. One Flux Kustomization per app, with shared settings patched in once by `cluster-apps`.
2. One Flux Kustomization for everything, with each app a plain Kustomize folder of HelmReleases.
3. One Flux Kustomization per namespace.

# Outcome

Option 1. `dependsOn` orders CRD providers before their users (cnpg before the Postgres clusters, rook before
rook-ceph-pve, external-secrets before its stores), and each app fails, suspends and reconciles on its own. The
boilerplate that made it heavy now lives in `cluster-apps`' `patches`. Every app is one flat folder: `ks.yaml` next to a `kustomization.yaml` that lists the manifests and leaves `ks.yaml`
out. The template's `app/` subfolder was dropped as a needless level; a second Kustomization for the same app gets its
own subfolder (external-secrets' `stores/`).

Option 2 fails its dry run on a fresh cluster when an app's custom resources sit next to the chart that installs
their CRDs, and one bad file blocks every app. Option 3 has the same problem within a namespace, and a namespace
isn't the unit things depend on.

# Consequences

- Good: a `ks.yaml` holds only name, path, `dependsOn`, health checks, substitutions and deliberate overrides.
- Good: every HelmRelease gets the same remediation, so a failed install keeps retrying instead of stalling.
- Bad: a setting patched in by `cluster-apps` overrides the same field in a `ks.yaml` or HelmRelease. An app that
  needs a different value needs its own patch target in `cluster-apps`.

# Confirmation

`ks.yaml` files have no `decryption`, `substituteFrom`, `retryInterval` or `timeout`, and HelmReleases have no
remediation block, except as documented overrides.
