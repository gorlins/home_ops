---
type: Watchlist
title: Unofficial and single-maintainer dependencies
description: Charts, images, tools and providers that come from a third party or a one-person project instead of the official route, why each is used, and the way off it.
tags: [security, supply-chain, dependencies, renovate]
status: draft
generated: { by: "process:claude-code", at: "2026-12-20T19:57:00Z" }
verified:
  - { by: "human:gorlins", at: "2026-12-20T19:47:22Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-20T19:42:13Z", x-home-ops-via: pr }
  - { by: "human:gorlins", at: "2026-12-20T17:59:31Z", x-home-ops-via: pr }
sources:
  - id: renovate-config
    resource: ../../.renovaterc.jsonc
  - id: workflows
    resource: ../../.github/workflows
  - id: terraform-providers
    resource: ../../main.tf
  - id: stacks
    resource: ../../stacks
---

# Why this list exists

Most of what runs here comes from the project that makes it: its own chart, its own image, its own registry.
Some pieces don't. They come from a **repackager** (a mirror, a rebuild, a generic chart, a community fork) or from a
project that **one person** keeps alive. Either can disappear, stall, or be taken over, and a takeover reaches the
clusters quickly because [Renovate](../gitops/renovate.md) auto-merges minor and patch updates after 3 days. This is the
supply-chain row of the [threat model](exposure.md), made concrete.

This page is a watchlist, not an inventory: the config is the source of truth for versions and where each piece is used.
It lists only the exceptions, with the reason each is tolerated and the way off it. Anything not listed is assumed to come
from its official source (for example Cilium, cert-manager, Rook, CloudNativePG, Longhorn, Authentik, Gitea, Grafana,
Loki, kube-prometheus-stack, External Secrets, Immich, Traefik, Dex, Omni, the `community.*` Ansible collections and
`k3s-io/k3s-ansible`). When you add a dependency that isn't from its official source, add it here; when you replace one,
remove it.

**Default:** prefer the upstream project's own chart, image and registry, as close to its defaults as possible
(`AGENTS.md`, "Config close to upstream defaults"). A third-party route needs a reason written here.

# Third-party distributions of an official thing

The software is official; the package around it isn't.

| What | Where | Why it's used | Way off it |
|---|---|---|---|
| `ghcr.io/home-operations/charts-mirror` (external-dns) | [cloudflare-dns](../../kubernetes/apps/network/cloudflare-dns/ocirepository.yaml) | Inherited from the cluster template. Upstream (kubernetes-sigs) publishes the chart only as a classic HTTP Helm repo, and the mirror re-publishes it as OCI so every app looks the same. | **Easy, recommended.** Switch to a `HelmRepository` on the upstream URL, as metrics-server, Longhorn, Rook and CloudNativePG already do. |
| `home-operations/k8s-sidecar` image | Grafana, Loki and Gatus sidecars | Inherited from the template; a rebuild of `kiwigrid/k8s-sidecar`, which is what the Grafana and Loki charts use by default. | **Easy.** Drop the image override in Grafana and Loki to get the chart's default; point Gatus at the kiwigrid image. |
| `bjw-s-labs` `app-template` chart | [Gatus](../../kubernetes/apps/observability/gatus), [cloudflare-tunnel](../../kubernetes/apps/network/cloudflare-tunnel), [samba](../../kubernetes/apps/rook-ceph-pve/samba) | None of these apps had a chart that fit, and the Flux decision is Helm-first ([Flux](../gitops/flux.md)). One generic chart, mostly by one maintainer, very widely used in home-ops repos. | Per app: an upstream chart if one now fits (Cloudflare publishes its own tunnel charts), otherwise plain manifests in a Flux `Kustomization`. Revisit if the chart stalls. |
| `piraeusdatastore` snapshot-controller chart | [snapshot-controller](../../kubernetes/apps/kube-system/snapshot-controller/ocirepository.yaml) | Upstream (`kubernetes-csi/external-snapshotter`) ships kustomize manifests, not a chart. Piraeus (LINBIT) maintains the de-facto chart. | A Flux `GitRepository` + `Kustomization` on upstream's tagged manifests. Low urgency. |
| `k8s-gateway` chart and image | [k8s-gateway](../../kubernetes/apps/network/k8s-gateway) | Split DNS for the internal gateway ([Ingress and DNS](../networking/ingress-and-dns.md)). The original `ori-edge/k8s_gateway` is abandoned; this is the community fork it points to, run by a small group. | external-dns writing to the LAN's own DNS server (it already runs for Cloudflare), which also removes a DNS hop inside the cluster. |
| `ghcr.io/caddybuilds/caddy-cloudflare:latest` | [nextcloud_aio stack](../../stacks/nextcloud_aio/docker-compose.yml) | Caddy with the Cloudflare DNS plugin, so Nextcloud gets a certificate without opening port 80. A third-party build, on `latest`, so Renovate can't track or hold it. | **Highest priority on this page.** Put Nextcloud behind the per-host Traefik ([decision](../decisions/2026-12-18-traefik-on-each-docker-host.md)), which already does DNS-01 with Cloudflare, and drop Caddy. Failing that, build from the official `caddy:builder` image. |
| `mirror.gcr.io` (envoy-gateway chart, CoreDNS image) | [envoy-gateway](../../kubernetes/apps/network/envoy-gateway/ocirepository.yaml), [coredns](../../kubernetes/apps/kube-system/coredns/helmrelease.yaml) | Google's pull-through cache of Docker Hub, so the content is upstream's and digests match; avoids Docker Hub rate limits. | Point at `docker.io` if the mirror ever goes. Low concern. |
| `flux-operator` / `flux-instance` (ControlPlane) | [flux-system](../../kubernetes/apps/flux-system) | Not part of the CNCF Flux project, but written by Flux maintainers and the install route Flux's docs recommend. The k3s cluster uses plain `flux bootstrap` output instead. | `flux bootstrap` (as on k3s). Low concern. |

# Tools and providers from one person or a small community

| What | Where | Why it's used | Way off it |
|---|---|---|---|
| talhelper | [`talos/`](../../talos) | Already recorded as abandoned and under review in [Talos cluster](../clusters/talos-cluster.md#generate-machine-config-with-talhelper-to-be-replaced). | See that decision (Omni, Terraform, or k3s). |
| `bpg/proxmox` Terraform provider | [`main.tf`](../../main.tf), `modules/proxmox` | Proxmox publishes no provider. bpg's is the actively maintained community one ([Proxmox](../hardware/proxmox.md)). | No official option. `Telmate/proxmox` is the other community provider. Keep. |
| `carlpett/sops` Terraform provider | [`proxmox.tf`](../../proxmox.tf) | Reads `*.enc.yaml` secrets. One maintainer. | Read the same secrets from AWS Parameter Store with the `hashicorp/aws` provider already in use, in line with [internet credentials in Parameter Store](../decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md). |
| `poseidon/ct` Terraform provider | [`coreos.tf`](../../coreos.tf) | Renders Butane to Ignition for the Fedora CoreOS test VM. One maintainer. | Drop it with the CoreOS test, or render with the official `butane` CLI. |
| kube-vip | [k3s_server role](../../ansible/roles/k3s_server) | API VIP for the k3s cluster ([k3s cluster](../clusters/k3s-cluster.md)). Official image, small project. | keepalived on the servers, as the Proxmox hosts already use. |
| GitHub Action `mshick/add-pr-comment` | [`.github/workflows/flux-local.yaml`](../../.github/workflows/flux-local.yaml) | Posts the flux-local diff on the PR. Pinned by digest. CI only: a takeover reaches the repo token, not the clusters directly. (`tj-actions/changed-files`, hijacked in March 2025, was replaced by a `git diff` step; `EndBug/label-sync` went with the unused PR labeler.) | Optional: `actions/github-script` or `gh` in a `run` step. |
| `flux-local` (allenporter) | [`.github/workflows/flux-local.yaml`](../../.github/workflows/flux-local.yaml) | Renders and diffs HelmReleases in CI. One maintainer, pinned by digest. | `flux build` / `helm template` in a script. |
| OKF validator | [`scripts/okf/validate.sh`](../../scripts/okf/validate.sh) | The format's reference validator, fetched at a pinned commit. CI only. | Pinned already; nothing to do. |

# Official, but kept alive by one person or a small team

The route is the official one; the risk is the project's bus factor. Watch for stalled releases.

| What | Exit if it stalls |
|---|---|
| Gatus | Blackbox exporter + Alertmanager (an archived app here). |
| Backrest | Backups are a plain restic repository, so the data isn't locked in; restic's CLI or another restic front end reads it. |
| Komodo | Compose stacks deployed by Ansible, or another compose GitOps tool. The stacks themselves are plain Compose files ([Compose stacks](../apps/compose-stacks.md)). |
| OpenMediaVault (and its omv-extras plugins) | Plain Debian with Samba/NFS from Ansible. Shares are on CephFS, not inside OMV ([CephFS layout](../storage/cephfs.md)). |
| Spegel | Remove it: nodes fall back to pulling from the registries. |

# Ideas, not decided

- Leave third-party entries above out of Renovate's auto-merge, so a hijacked small upstream needs a human to merge.
- Pin every image here by digest.
