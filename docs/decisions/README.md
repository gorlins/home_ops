# Decision log

One file per decision, numbered, append-only. Start from [`_template.md`](./_template.md).
`confidence: inferred` = reconstructed from the repo on 2026-11-29 and not yet
reviewed by the owner. Flip it to `confirmed` (and fix the reasoning) once reviewed.

| ID | Decision | Status | Confidence |
|----|----------|--------|------------|
| [0001](./0001-record-decisions-in-repo.md) | Record decisions as Markdown ADRs in this repo | accepted | confirmed |
| [0002](./0002-talos-on-proxmox.md) | Talos Linux VMs on Proxmox (replacing k3s on MicroOS) | accepted | inferred |
| [0003](./0003-talhelper-for-talos-config.md) | talhelper for Talos config (not Terraform, not Omni) | accepted | inferred |
| [0004](./0004-flux-gitops-from-cluster-template.md) | Flux GitOps on the onedr0p cluster-template layout | accepted | inferred |
| [0005](./0005-cilium-cni-no-kube-proxy.md) | Cilium CNI, kube-proxy replacement, L2 LB (replacing MetalLB) | accepted | inferred |
| [0006](./0006-sops-age-secrets.md) | SOPS + age for secrets in git | accepted | inferred |
| [0007](./0007-tiered-storage.md) | Tiered storage: external Proxmox Ceph, Longhorn, local-path | accepted | inferred |
| [0008](./0008-cloudnativepg-with-b2-backups.md) | CloudNativePG per app, barman-cloud backups to B2 | accepted | inferred |
| [0009](./0009-envoy-gateway-and-split-dns.md) | Envoy Gateway + split DNS + Cloudflare tunnel | accepted | inferred |
| [0010](./0010-authentik-sso.md) | Authentik SSO (Dex for Omni) | accepted | inferred |
| [0011](./0011-secure-boot-vms.md) | Secure Boot + TPM on Talos VMs | accepted | inferred |
| [0012](./0012-renovate-automerge.md) | Renovate with branch auto-merge for minor/patch | accepted | inferred |
| [0013](./0013-terraform-for-proxmox-templates.md) | Terraform (bpg/proxmox) for VM templates | accepted | inferred |
| [0014](./0014-observability-stack.md) | kube-prometheus-stack, Grafana, Loki, Gatus | accepted | inferred |
| [0015](./0015-gitea-runner-dind.md) | Gitea + act runner with privileged dind | accepted | confirmed |
| [0016](./0016-docker-compose-for-out-of-cluster.md) | Docker Compose stacks for out-of-cluster services | accepted | inferred |
