# Directory Update Log

## 2026-12-21
* **Verification**: The owner signed off on PR 416 again (review, 2026-12-21T15:34:42Z), with the decision adopted: `open-questions`, `storage/storage-classes`, [Ceph for critical data, Longhorn for cluster-local data](decisions/2026-12-21-storage-split-ceph-critical-longhorn-local.md).
* **Decision**: [Ceph for critical data, Longhorn for cluster-local data](decisions/2026-12-21-storage-split-ceph-critical-longhorn-local.md) is decided: the owner adopted all six per-workload choices as proposed; the storage-split open question is closed.
* **Verification**: The owner signed off on PR 416 (review, 2026-12-21T15:27:00Z), as a draft: `open-questions`, `storage/storage-classes`, [Proposed: Ceph for critical data, Longhorn for cluster-local data](decisions/2026-12-21-storage-split-ceph-critical-longhorn-local.md).
* **Decision**: [Proposed: Ceph for critical data, Longhorn for cluster-local data](decisions/2026-12-21-storage-split-ceph-critical-longhorn-local.md) (draft): the owner's storage split, with open choices per workload; replaces the "cohesive storage plan" open question. Notes that Gitea's repositories have no off-site copy today (`storage/storage-classes`).
* **Update**: `AGENTS.md` asks for one concept per line (semantic line breaks) in docs and comments,
  so a change to one idea shows in a diff as that line only.
* **Verification**: The owner signed off on PR 414 (review, 2026-12-21T13:15:50Z): `hardware/ansible`, `hardware/proxmox`, [Proxmox node reboots live-migrate HA VMs](decisions/2026-12-21-node-reboots-migrate-ha-vms.md).
* **Decision**: [Proxmox node reboots live-migrate HA VMs](decisions/2026-12-21-node-reboots-migrate-ha-vms.md): `pve_upgrade` drains each node with HA maintenance mode before rebooting it; the HA `shutdown_policy` is `migrate`, set by a new `proxmox_cluster_options` in `proxmox.tf`.
* **Verification**: The owner signed off on PR 409 (review, 2026-12-21T11:55:47Z): `hardware/ansible`, [One site playbook, and each host gets each role once](decisions/2026-12-21-one-site-playbook-each-role-once.md).
* **Decision**: [One site playbook, and each host gets each role once](decisions/2026-12-21-one-site-playbook-each-role-once.md): `site.yml` runs `proxmox.yml`, `ceph.yml`, `hosts.yml` (was `vms.yml`) and `komodo.yml`, which stays its own playbook; `docker` no longer runs two or three times per Docker host, or at all on `omv`.
* **Verification**: The owner signed off on PR 356 (review, 2026-12-21T03:34:08Z), as a draft: `clusters/k3s-cluster`, `clusters/talos-cluster`, `hardware/nodes`, `open-questions`, [Proposed: Talos clusters managed by Omni from a small management cluster](decisions/2026-12-13-kubernetes-platform-and-hardware.md).

## 2026-12-20
* **Verification**: The owner signed off on PR 399 (review, 2026-12-21T02:03:16Z): `networking/remote-access`, [Rejected: Tailscale on the Proxmox hosts as a backup](decisions/2026-12-20-tailscale-backup-rejected.md).
* **Decision**: [Rejected: Tailscale on the Proxmox hosts as a backup to Teleport](decisions/2026-12-20-tailscale-backup-rejected.md): drafted in PR 399, not adopted; Teleport alone is enough.
* **Verification**: The owner signed off on PR 407 (review, 2026-12-21T01:46:31Z): `security/third-party-dependencies`.
* **Verification**: The owner signed off on PR 403 (review, 2026-12-20T19:43:43Z): `security/third-party-dependencies`.
* **Verification**: The owner signed off on PR 405 (review, 2026-12-20T19:47:22Z): `security/third-party-dependencies`.
* **Verification**: The owner signed off on PR 402 (review, 2026-12-20T19:42:13Z): `security/third-party-dependencies`.
* **Verification**: The owner signed off on PR 401 (review, 2026-12-20T19:37:36Z): `hardware/external-services`, `networking/ingress-and-dns`, `networking/remote-access`, `security/exposure`, [Remote admin access through UniFi Teleport](decisions/2026-12-20-remote-access-through-unifi-teleport.md).
* **Decision**: [Remote admin access through UniFi Teleport](decisions/2026-12-20-remote-access-through-unifi-teleport.md): new [Remote access](networking/remote-access.md) concept; no code. Tailscale on the Proxmox hosts follows as a backup on trial, in its own PR.
* **Verification**: The owner signed off on PR 400 (review, 2026-12-20T17:59:31Z): `security/third-party-dependencies`.
* **Update**: [Unofficial and single-maintainer dependencies](security/third-party-dependencies.md), a watchlist of what doesn't come from its official source, with the reason and the way off each.
* **Verification**: The owner signed off on PR 398 (review, 2026-12-20T13:36:38Z): `apps/compose-stacks`, `storage/cephfs`, [Backrest backs up the NAS's own mounts](decisions/2026-12-20-backrest-backs-up-the-nas-mounts.md).
* **Decision**: [Backrest backs up the NAS's own mounts](decisions/2026-12-20-backrest-backs-up-the-nas-mounts.md), replacing its own `client.backup` group mounts; the `backrest` Stack moves into `stacks/komodo.toml`.

## 2026-12-19
* **Verification**: The owner signed off on PR 393 (review, 2026-12-19T14:09:11Z): `apps/compose-stacks`, [Komodo follows git by polling](decisions/2026-12-19-komodo-gitops-by-polling.md).
* **Decision**: [Komodo follows git by polling](decisions/2026-12-19-komodo-gitops-by-polling.md): `stacks/komodo.toml` declares Stacks and a 5-minute `gitops` Procedure.
* **Verification**: The owner signed off on PR 391 (review, 2026-12-19T01:47:50Z): `hardware/ansible`.
* **Update**: Every Komodo agent gets Traefik's per-host files from `komodo.yml`, so the `docker` host moves to `stacks/traefik` too; Paperless joins the `traefik` network.
* **Verification**: The owner signed off on PR 390 (review, 2026-12-19T01:28:27Z): [The Traefik stack owns its network](decisions/2026-12-19-traefik-stack-owns-its-network.md).
* **Decision**: [The Traefik stack owns its network](decisions/2026-12-19-traefik-stack-owns-its-network.md) (`traefik`), replacing the Ansible-made `public` network; Traefik leaves host networking.
* **Verification**: The owner signed off on PR 387 (review, 2026-12-19T00:49:52Z): `apps/compose-stacks`, [Ansible deploys Traefik on the Komodo host](decisions/2026-12-19-ansible-deploys-traefik-on-the-komodo-host.md).
* **Decision**: [Ansible deploys Traefik on the Komodo host](decisions/2026-12-19-ansible-deploys-traefik-on-the-komodo-host.md), since Komodo can't redeploy the Traefik its own UI is behind.

## 2026-12-18
* **Verification**: The owner signed off on PR 385 (review, 2026-12-19T00:27:25Z): `hardware/ansible`, `okf/decision-records`.
* **Update**: The owner's standing preferences, kept until now in agent memory, move into the repo: documentation rules, PR scope and infrastructure principles in `AGENTS.md`, how Ansible roles are written in [Ansible](hardware/ansible.md), and what deserves a decision record in [Recording decisions](okf/decision-records.md).
* **Verification**: The owner signed off on PR 383 (review, 2026-12-18T22:22:25Z): `apps/compose-stacks`, `hardware/ansible`, `open-questions`, [Traefik on each Docker host](decisions/2026-12-18-traefik-on-each-docker-host.md) and [Playbooks per host or host group](decisions/2026-12-18-playbooks-per-host-or-host-group.md).
* **Decision**: Ansible playbooks are organised by host or host group, each play listing every role its hosts need, not one playbook per service; clusters keep one playbook per layer ([decision](decisions/2026-12-18-playbooks-per-host-or-host-group.md)). The `traefik` role runs in `omv`'s play; OMV's UI moves to port 8000.
* **Decision**: Traefik runs on each Docker host from one Komodo stack in git (`stacks/traefik`, one Stack per host); Ansible writes only per-host files (the Cloudflare token from Parameter Store, `traefik_host_routes` for services outside Docker). On `omv` it takes 443 and serves OMV's UI (moved to 8000 by the `omv` role), and the File Browser plugin. Supersedes certbot plus the OMV RPC hook, both removed (the `omv` role cleans them off the host) ([decision](decisions/2026-12-18-traefik-on-each-docker-host.md)).
* **Verification**: The owner signed off on PR 384 (review, 2026-12-19T00:20:12Z): `apps/compose-stacks`, `storage/cephfs`, [Backrest is a Komodo stack on the NAS](decisions/2026-12-18-backrest-komodo-stack-with-its-own-mounts.md).
* **Decision**: [Backrest is a Komodo stack on the NAS, reading its own read-only mounts](decisions/2026-12-18-backrest-komodo-stack-with-its-own-mounts.md); replaces the Backrest part of the NAS record.
* **Update**: `omv` joins the Komodo Periphery agents (`komodo_agents` group, which replaces `tag_komodo_agent` in `komodo.yml`), keeping OMV's own Docker.
* **Verification**: The owner signed off on PR 378 (review, 2026-12-18T13:00:24Z): [OMV's certificate](decisions/2026-12-18-omv-certificate-from-certbot-on-the-host.md).
* **Decision**: [OMV's certificate](decisions/2026-12-18-omv-certificate-from-certbot-on-the-host.md) is decided (was a draft): the owner reviewed and merged PR 377.
* **Verification**: The owner signed off on PR 377 (review, 2026-12-18T03:48:12Z): `hardware/ansible`, `open-questions`, [Machine-specific roles by host name; Proxmox tags for categories](decisions/2026-12-18-machine-roles-by-name-tags-for-categories.md) and [OMV's certificate](decisions/2026-12-18-omv-certificate-from-certbot-on-the-host.md).
* **Decision**: Proxmox tags assign only broad categories of VM (OS, `cephfs-client`); a role for one particular machine is assigned by naming the host in the playbook ([decision](decisions/2026-12-18-machine-roles-by-name-tags-for-categories.md)).
* **Decision (draft)**: OMV's web UI certificate comes from certbot on the NAS, with a deploy hook that imports each renewal into OMV through its RPC, instead of a reverse proxy. The old snap certbot never updated OMV, so the certificate expired ([OMV's certificate](decisions/2026-12-18-omv-certificate-from-certbot-on-the-host.md)).
* **Update**: New `certbot` role (Let's Encrypt by Cloudflare DNS-01) and `omv` role (the hook into OMV), run together in `vms.yml` on `omv`, named in the playbook. `certbot` is the first Ansible role to read AWS Parameter Store, for the shared Cloudflare DNS token (`hardware/ansible`).

## 2026-12-17
* **Verification**: The owner signed off on PR 354 (review, 2026-12-18T03:49:08Z): `storage/cephfs`, [OpenMediaVault on one VM is the NAS](decisions/2026-12-17-one-nas-vm-for-shares-and-backups.md) and the superseded pod record.
* **Decision**: The NAS is one OpenMediaVault VM: a 7.0+ kernel from trixie-backports for aes256k mounts, `share` subvolumes mounted by Ansible, shares and users in OMV's UI, Backrest (restic to B2) beside it. Settings in a dedicated NAS UI may stay on the host. Supersedes the Kubernetes Samba pod, which stays in git switched off ([OpenMediaVault on one VM is the NAS](decisions/2026-12-17-one-nas-vm-for-shares-and-backups.md)).
* **Update**: `storage/cephfs`: SMB comes from the OMV VM; migration step 3 moves shares onto it.
* **Update**: `cephfs_client` mounts a list of paths per host (`cephfs_client_mounts`, root by default) and fails early on a kernel older than 7.0; `omv` keeps its root mount until its shares move (`storage/cephfs` migration step 1).
* **Verification**: The owner signed off on PR 376 (review, 2026-12-17T05:10:37Z): `gitops/external-secrets`.
* **Update**: `gitops/external-secrets`: the example single-value name is now the shared `cloudflare/CF_DNS_API_TOKEN`; the Secret's key uses the same NAME, mapped with `env` when an app reads another variable.
* **Verification**: The owner signed off on PR 374 (review, 2026-12-17T02:34:58Z): `gitops/external-secrets`.
* **Update**: `gitops/external-secrets`: a single value goes under a logical group: the namespace by default, or e.g. the provider when several apps use its credentials (`cloudflare/TUNNEL_TOKEN`).
* **Verification**: The owner signed off on PR 372 (review, 2026-12-17T02:01:28Z): `gitops/external-secrets`.
* **Update**: `gitops/external-secrets`: a secret with one value is a plain parameter named `<namespace>/<ENV_VAR_NAME>`, read with `data`; JSON only for values a provider issues together (such as a B2 key), named after its Secret.

## 2026-12-16
* **Verification**: The owner signed off on PR 371 (review, 2026-12-16T02:13:28Z): `gitops/external-secrets`.
* **Update**: `gitops/external-secrets`: a parameter is named after the Kubernetes Secret it becomes (the `ExternalSecret` shares the name through a YAML anchor), and its Data type is `text`, also for JSON.
* **Verification**: The owner signed off on PR 362 (review, 2026-12-16T01:16:14Z).
* **Update**: `security/secret-inventory` is now "Where secrets go": which kind of secret goes in which store, and only the secrets kept by hand outside code. Each secret's grant, revocation and scope belong in a comment where it is defined.

## 2026-12-14
* **Verification**: The owner signed off on PR 359 (review, 2026-12-14T22:41:48Z): `storage/storage-classes` and [Longhorn backs up only volumes that opt in](decisions/2026-12-14-longhorn-backups-opt-in.md).
* **Decision**: Longhorn backs up only volumes that opt in to the `backup` group. The monthly system backup had `volume-backup-policy: if-not-present`, which sent every volume to B2; it is now `disabled` ([Longhorn backs up only volumes that opt in](decisions/2026-12-14-longhorn-backups-opt-in.md)).
* **Update**: `storage/storage-classes` says Longhorn backups are opt-in and points to `jobs.yaml` for how to label a PVC.

## 2026-12-13
* **Creation**: Draft decision record [Proposed: Talos clusters managed by Omni from a small management cluster](decisions/2026-12-13-kubernetes-platform-and-hardware.md), weighing Talos (Omni, Cluster API, Rancher, talstomize, topf, Terraform) against k3s (CoreOS, MicroOS, Flatcar), with a management/prod/dev cluster split and a hardware plan. Not decided; linked from `clusters/talos-cluster` and `open-questions`.
* **Update**: `hardware/nodes` lists every bare-metal machine, the platform it runs directly, its CPU, memory, disks and NICs, and how the Proxmox nodes use their disks.
* **Verification**: The owner signed off on PR 354 (review, 2026-12-13T05:48:02Z): `storage/cephfs`, `security/secret-inventory`, and [Serve CephFS shares over SMB from a samba-container pod on Kubernetes](decisions/2026-12-12-smb-gateway-samba-container-on-kubernetes.md).
* **Update**: LAN DNS is split: the UniFi gateway answers its own records first and forwards the rest of the domain to k8s-gateway (added 2026-12-13, tested with `dig`), so Talos apps need no hand-made records. An earlier version of `networking/ingress-and-dns` described this before it existed (`networking/ingress-and-dns`).
* **Verification**: The owner signed off on this text of `networking/ingress-and-dns` in a review of PR 354 (2026-12-13T05:48:02Z), before it moved to its own PR.

## 2026-12-12
* **Decision**: SMB shares of CephFS come from the Samba project's samba-server container with sambacc, deployed by Flux in Kubernetes (the Talos worker VMs today) and reaching CephFS through `vfs_ceph_new` as `client.smb`, the way Ceph's smb mgr module does under cephadm. Flatcar was ruled out because no channel's kernel reads aes256k keys ([Serve CephFS shares over SMB from a samba-container pod on Kubernetes](decisions/2026-12-12-smb-gateway-samba-container-on-kubernetes.md)).
* **Update**: Added the `rook-ceph-pve/samba` app, switched off until its one-time setup is done (`storage/cephfs`, `security/secret-inventory`).
* **Verification**: The owner signed off on PR 352 (review, 2026-12-12T05:33:56Z): `gitops/flux`, `overview`, `conventions`, `networking/cilium`, `networking/ingress-and-dns`, `networking/lan`, `security/exposure`, `security/identity`, `security/secret-inventory`, `storage/storage-classes`, `hardware/external-services`.
* **Verification**: The owner verified [One Flux Kustomization per app, shared settings set once](decisions/2026-12-12-flux-kustomization-per-app.md) with a file comment on PR 352 (2026-12-12T05:32:28Z).
* **Decision**: Keep one Flux Kustomization per app in the Talos cluster, with settings every app shares patched in once by `cluster-apps` ([One Flux Kustomization per app, shared settings set once](decisions/2026-12-12-flux-kustomization-per-app.md)).
* **Update**: Every app is now one flat folder (`ks.yaml` + `kustomization.yaml`, no `app/`); removed `cluster-meta`; added the missing `namespace.yaml` files; the `sops-age` key now exists only in `flux-system` (`gitops/flux`, `overview`, `security/secret-inventory`, `storage/storage-classes`, `hardware/external-services`, and paths in `conventions`, `networking/*`, `security/*`).
* **Verification**: The owner signed off on PR 350 (review, 2026-12-12T04:43:41Z): `gitops/external-secrets`, `hardware/external-services`, `open-questions`, `security/secret-inventory`.
* **Verification**: The owner verified `gitops/secrets` with a file comment on PR 350 (2026-12-12T04:36:06Z).
* **Verification**: The owner verified [Credentials that work from the internet live in AWS SSM Parameter Store](decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md) with a file comment on PR 350 (2026-12-12T04:35:01Z).
* **Decision**: Credentials that work from the internet move to AWS SSM Parameter Store, read by External Secrets; the read-only IAM key (Terraform, `aws.tf`) is loaded by hand at cluster build and never committed. Authentik's secret key moves too: it doubles as an API token, and LAN logins keep working offline because the Secret stays in the cluster ([Credentials that work from the internet live in AWS SSM Parameter Store](decisions/2026-12-12-internet-credentials-in-aws-parameter-store.md)).
* **Creation**: `gitops/external-secrets`: how to load the AWS key into a cluster and add parameters.
* **Update**: Installed External Secrets Operator in the Talos cluster with the `aws-ssm` ClusterSecretStore; no secret has moved yet (`gitops/secrets`, `security/secret-inventory`, `hardware/external-services`).
* **Verification**: The owner signed off on PR 343 (review, 2026-12-12T03:47:43Z): `storage/cephfs`, `storage/storage-classes`, and `open-questions`.
* **Verification**: The owner verified two decision records with line comments on PR 343: [One CephFS file system, and Proxmox keeps its defaults](decisions/2026-12-11-one-cephfs-proxmox-keeps-defaults.md) (2026-12-12T03:20:49Z) and [Every CephFS mount is a subvolume, grouped by data type](decisions/2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md) (2026-12-12T03:18:50Z).
* **Creation**: `storage/cephfs`: who mounts what on CephFS today, the target layout, and a migration plan. Nothing on the cluster changes yet.
* **Decision**: Keep one CephFS file system with Proxmox's storage at its root, as Proxmox sets it up; no dedicated file system for Proxmox ([One CephFS file system, and Proxmox keeps its defaults](decisions/2026-12-11-one-cephfs-proxmox-keeps-defaults.md)).
* **Decision**: Every other CephFS mount is a subvolume, in groups by kind of data (`share`, `apps`, `csi`); subvolumes, caps and snapshot schedules are made in the Ceph dashboard, and hosts declare their mounts in `cephfs_client` ([Every CephFS mount is a subvolume, grouped by data type](decisions/2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md)).
* **Verification**: The owner signed off on every concept in PR 344 (review, 2026-12-12T03:13:04Z): `conventions`, `okf/trust`, `okf/decision-records`, and the three records in `decisions/`.

## 2026-12-11
* **Decision**: Nothing an agent writes merges unverified. When the owner signs off on a PR, the agent records it with `scripts/okf/verify.py stamp` as a `verified` event on each changed concept, and `OKF Validate` fails while any changed concept lacks one. So everything on `main` is verified, and agents don't audit it routinely ([Merge to main counts as verification](decisions/2026-12-11-merge-to-main-counts-as-verification.md)).
* **Decision**: Explicit human review is per decision, not per file ([Verify decisions, not files](decisions/2026-12-11-verify-decisions-not-files.md)).
* **Decision**: New decisions are immutable, dated, MADR-shaped records in `decisions/`, superseded by later records, with `decisions/index.md` as the live list of current decisions. Partly reverses the earlier rejection of ADRs ([Record decisions as immutable records](decisions/2026-12-11-immutable-decision-records.md)).
* **Update**: Repo Python tooling is a uv environment: the root `pyproject.toml` and `uv.lock` (PyYAML for now), installed into `.venv` by `uv sync`, the same venv `.mise.toml` activates. The OKF workflows install from the lock instead of pinning packages inline.
* **Creation**: `okf/trust` and `okf/decision-records`, which take over the trust, verification and decision sections of `conventions`.
* **Update**: Moved Komodo Core in, and switched Periphery from a container to a systemd service, following Komodo's own install script, with Core and Periphery on one pinned version, in `komodo.yml`. Core's secrets and the agents' onboarding key are in SOPS, so nothing under `/etc/komodo` has to be copied when a VM is rebuilt. Traefik isn't managed here yet; its Cloudflare token needs a home outside git first (`hardware/ansible`).
* **Fix**: The Proxmox mgrs are scraped by one ServiceMonitor, owned by Flux, that labels Ceph metrics `cluster="ceph"`. Rook's own scrape setup is off: it forced `cluster="rook-ceph-pve"` and, next to a hand-written second ServiceMonitor, made every Ceph series exist twice so Grafana panels failed with "found duplicate series". Go back to Rook's once it has `monitoring.relabelings` (`observability/monitoring`).
* **Fix**: The `pve_ceph` role's read-only `ceph` commands also run under `--check`, so a dry run of `ceph.yml` no longer fails on their missing output. `ceph.yml` (after `proxmox.yml`) is the playbook for the dashboard and RGW (`hardware/ansible`).
* **Fix**: The `pve_ceph` role installs `ceph-mgr-cephadm` without enabling it, so the Ceph 20.2 dashboard's home page stops showing a 500 toast for the missing cephadm module on every refresh (`hardware/proxmox`).
* **Update**: The Ceph dashboard points at the Talos cluster's Prometheus, Alertmanager and Grafana (`prometheus`/`alertmanager`/`grafana.<domain>`), set by the `pve_ceph` role (`hardware/proxmox`, `observability/monitoring`).
* **Fix**: The `pve` role orders node certificates with `force` when the ACME domains or the certificate's names differ from `pve_acme_domains`; Proxmox refuses to replace an existing certificate otherwise (`hardware/proxmox`).

## 2026-12-10
* **Decision**: Ceph RGW (S3) is set up by the `pve_ceph` Ansible role instead of by hand: a gateway on every Proxmox node, settings in the config database, TLS through each node's nginx on port 7443. Users and buckets aren't managed by the role. Motivated by a possible S3 backend for Terraform state, which isn't decided (`hardware/proxmox`, `storage/storage-classes`).
* **Decision**: `pve.<domain>` and `ceph.<domain>` move to a keepalived VIP on the Proxmox nodes, and every node's ACME certificate now carries both names (set by the `pve` role with `community.proxmox`), so the UIs survive a node going down. Before, `pve.<domain>` was a CNAME to `pve-3` (`hardware/proxmox`).
* **Update**: The Ceph dashboard is served over HTTPS as `ceph.<domain>` by each Proxmox node's nginx with the Proxmox certificate, instead of plain HTTP on the active mgr's IP. Standby mgrs answer 503 so nginx finds the active one; the Proxmox UI is now nginx's explicit default server (`hardware/proxmox`).
* **Fix**: The `pve_ceph` role turns the Ceph mgr dashboard back on and installs `python3-jmespath` and `python3-xmltodict`. It had been off since Proxmox's Ceph 20.2.1 crashed it on a missing `smb` mgr module, which 20.2.5 ships again (`hardware/proxmox`).
* **Decision**: komodo and nextcloud-aio move to Ubuntu 26.04 with the existing Ansible roles, reversing the Fedora CoreOS choice of 2026-12-09: CoreOS applies its config only on first boot, so changing these stateful hosts would mean rebuilding them. `coreos.tf` is switched off and kept for a possible k3s move; `butane/README.md` records what the test VM taught (`hardware/proxmox`).

## 2026-12-09
* **Decision**: Every Docker host keeps Docker's data directory on its own RBD disk (a second disk of the VM, runbook in `NOTES.md`), moved to a rebuilt VM with `qm disk move`. Terraform adds the disk to komodo and docker; the `docker_data_disk` role only keeps it mounted, and moving the data is manual. nextcloud-aio is first (`apps/compose-stacks`).
* **Decision**: komodo and nextcloud-aio will be rebuilt on Fedora CoreOS (Ubuntu, MicroOS and Flatcar were compared). Added the CoreOS image and a throwaway `fcos-test` VM (`coreos.tf`, `butane/`) to check that CephFS mounts with an aes256k key without `mount.ceph` (`hardware/proxmox`).
* **Fix**: `update_all.yml` now upgrades the Proxmox nodes with `serial: 1`. `throttle: 1` on the role's block had rebooted every node back to back without waiting for Ceph, and a run left `noout` set. `noout` is unset with retries, and also on failure (`hardware/ansible`).

## 2026-12-08
* **Fix**: `cephfs_client` installs `ceph-common` from Proxmox's `ceph-tentacle` repository on Debian trixie. Trixie's own Reef build can't read aes256k keys, so `mount.ceph` failed on omv with "Malformed input". The role now checks the version before mounting (`hardware/ansible`).
* **Update**: Moved the VM base roles (`common`, `qemu_vm`) and the Nextcloud AIO role in, with `vms.yml`. SSH keys stay with cloud-init; `common` no longer adds them. `snap` and `docker_data_mount` weren't used by any play and weren't ported; the Home Assistant role waits until it works (`hardware/ansible`).
* **Update**: Moved the Proxmox, Ceph, Proxmox Backup Server and rolling-upgrade roles in from the private Ansible repo, with `bare_metal.yml` and `update_all.yml`. Upgrades of the Proxmox nodes now wait for Ceph between reboots. Proxmox hosts stay configured over SSH; `community.proxmox` is for cluster objects later. Terraform-built VMs log in with the cloud-init user from Terraform's SOPS file (`hardware/ansible`).
* **Update**: Moved the CephFS client role in as `cephfs_client`, for VMs tagged `cephfs-client` (`vms.yml`). Each host mounts as its own CephFS-only cephx user, read from the cluster at run time; `client.admin` is refused and no key is committed (`hardware/ansible`).

## 2026-12-04
* **Creation**: `hardware/ansible`. Ansible moved under `ansible/` (with `ansible.cfg` kept at the root). The inventory is now static bare metal plus every running Proxmox VM read from the API, grouped by Proxmox tag (`tag_<tag>`). Ansible secrets use SOPS with the infra key, not Ansible Vault. No roles from the private repo have moved yet (`hardware/nodes`, `clusters/k3s-cluster`, `gitops/secrets`).
* **Decision**: Split the SOPS age key. A post-quantum infra key now encrypts the Terraform secrets (`*.enc.yaml`) and future Ansible vars; the classic Flux key keeps Kubernetes Secrets. The Talos PKI is still on the Flux key, and the Proxmox token and cloud-init password still need rotating (`gitops/secrets`, `security/secret-inventory`, `security/exposure` finding 1).
* **Update**: Where keys and secrets are backed up or stored outside the repo, including the password manager, is now explicitly private (`AGENTS.md`, `conventions` rule 5). Removed the existing mentions (`gitops/secrets`, `hardware/external-services`).
* **Update**: `age.key` now holds both private keys, so the `NOTES.md` command that creates `flux-system/sops-age` now reads the Flux-only `age.flux.key`.

## 2026-12-03
* **Decision**: Nothing committed, even encrypted, may grant access from the public internet. Credentials that do are to be rotated and stored elsewhere. This replaces "commit only revocable, scoped credentials" (`security/secret-inventory`, `security/exposure`, `gitops/secrets`).
* **Update**: Applied the owner's PR review. Public-exposure rules now cover every cluster and Docker host. `SECRET_DOMAIN` is recorded as not secret. Hardware models may be documented, but firmware and patch state stay private (`conventions`). Default VLAN is general management, and Cluster Storage is the private Ceph back-end network (`networking/lan`).
* **Update**: Documented the VLANs from the owner's controller: IDs, subnets, which device routes each, Proxmox management on the Default VLAN, each Proxmox host's three NICs, the addressing convention (same last octet per machine, matching the VM ID; static low, DHCP high), and the intended isolation (`networking/lan`).

## 2026-12-02
* **Decision**: Private security findings (live state the repo doesn't show) are kept in draft GitHub security advisories on this repo, never published (`conventions` rule 5, `security/exposure`).
* **Creation**: Security review, design level only. Added `security/exposure` (threat model, exposure by design, hardening plan),
  `security/secret-inventory` (what each committed credential is, how to revoke it, its target scope) and a draft `networking/lan`.
  Proposed splitting the age key (`gitops/secrets`) and listed ways to shrink Authentik's public exposure, including Cloudflare Access
  and a public Dex (`security/identity`). Records 12 findings that can be read from config. New rule: the bundle is public, so live state the repo doesn't show is tracked privately (`conventions`, `AGENTS.md`).
* **Update**: Added a temporary Renovate workaround that rewrites Ansible Galaxy git collections on github.com (k3s-ansible in `requirements.yaml`) to `owner/repo`, because the `github-tags` lookup got the full repo URL and failed with `no-result`. The details and TODO are in `.renovaterc.jsonc` (`gitops/renovate`).
* **Update**: Agent instructions now say to put details in comments next to the code and keep the knowledge bundle for higher-level material, and to mark workarounds with a `TODO` until upstream is fixed (`AGENTS.md`).
* **Update**: Set `metadata.namespace` on the `gitea` and `gitea-runner` HelmRepositories and HelmReleases. Both repositories are named `gitea`, so Renovate matched each release to both and logged `Excess registryUrls found for datasource lookup` (`gitops/renovate`).
* **Update**: Moved the Ceph CSI pin from the Rook chart to a per-driver image-set ConfigMap in `ceph-csi-drivers`. Rook v1.21 was blanking the old pin because it starts with `quay.io/cephcsi/cephcsi:v3.17` (`storage/storage-classes`).

## 2026-12-01
* **Update**: Hubble TLS certs now rotate via Cilium's certgen CronJob in both clusters. The chart's default `helm` method never renewed them, and they expired, breaking `hubble-relay` and the Cilium HelmRelease (`networking/cilium`).
* **Update**: Pinned the HelmReleases that had no chart version (dex, authentik, cloudnative-pg, plugin-barman-cloud, headlamp, traefik, rook-ceph-cluster) so Renovate tracks them, and fixed the `.mise.toml` entry in Renovate's `ignorePaths` (`gitops/renovate`).
* **Update**: Pinned `rook-ceph-pve`'s Ceph image to v20.2.5 to match Proxmox Ceph Tentacle, and capped Renovate to v20.2.x patches for it and the Grafana Ceph dashboards' tag (`storage/storage-classes`). Renovate now ignores everything under `archived/` (the old `archived/*` pattern missed nested files).
* **Update**: Renovate now offers `x.y.0` releases once they are 60 days old instead of never. Minor ones may auto-merge. Major updates also wait 60 days and are never auto-merged (`gitops/renovate`).

## 2026-11-30
* **Update**: Pinned Ceph CSI to v3.17.2 in the Rook operator values and capped Renovate below v3.18, because v3.18 needs x86-64-v3 CPUs (`storage/storage-classes`).
* **Verification**: Verified by the owner through file-level PR comments: `apps/gitea`, `clusters/talos-cluster`, `hardware/nodes`, `hardware/proxmox`, `gitops/flux`, `gitops/renovate`, `gitops/secrets`, `hardware/external-services`, `networking/cilium`, `networking/ingress-and-dns`, `observability/monitoring`, `security/identity`, `storage/postgres`, `storage/storage-classes`. The four relabelled concepts are verified at the relabel time, per the owner's instruction.
* **Update**: Relabelled the remaining inferred decisions in `apps/gitea`, `clusters/talos-cluster`, `hardware/nodes` and `hardware/proxmox` as confirmed, per the owner. A file-level `confirmed` PR comment now counts as verification (see Conventions).
* **Verification**: `apps/compose-stacks` verified by the owner (PR review comment, 2026-11-30T03:22:35Z).
* **Update**: Agents can now add `verified` for concepts the owner explicitly names as verified (see Conventions), including through a PR review comment that just says `verified` on the file.
* **Update**: Applied the second owner review: storage principles and known gaps, Cilium/Multus limits, the forward-auth blocker and Gateway API options, identity-provider options, Talos VMs on local storage, and a trimmed backlog. The validator is now fetched at a pinned commit instead of vendored.
* **Update**: Applied owner review. Confirmed the Flux, Renovate and SOPS decisions, and recorded the Helm-first reason for Flux, the age-key backup, Komodo, the per-stack plans for Compose apps, Gitea's scope, the talhelper replacement, and the private Ansible repo merge. Repo links are now relative paths.
* **Update**: Vendored the OKF reference validator into `scripts/okf/` and added the `OKF Validate` CI workflow.
* **Restructure**: Converted the knowledge base to an Open Knowledge Format v0.3 bundle. Organised it by theme instead of numbered ADRs; decisions now live in the topic they concern.
* **Update**: The k3s cluster is described as a second, in-progress cluster rather than a retired one. Recorded the plan to converge on `clusters/` for multiple clusters.

## 2026-11-29
* **Creation**: Initial knowledge dump reconstructed from the repo contents.
