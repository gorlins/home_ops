Every decision in force that has its own record, one line each with its outcome. Read this to know what is decided now;
open a record only for its reasoning. Older decisions are still inline in their topic's `# Decisions` section.
How to add one: [Recording decisions](../okf/decision-records.md).

# OKF practice

* [Merge to main counts as verification](2026-12-11-merge-to-main-counts-as-verification.md) - Nothing agent-written merges without the owner's sign-off recorded as a verified event on the branch, enforced by CI; so everything on main is verified.
* [Verify decisions, not files](2026-12-11-verify-decisions-not-files.md) - The unit of explicit human review is the decision (its own record), not the topic file; facts the repo shows are checked against config.
* [Record decisions as immutable records](2026-12-11-immutable-decision-records.md) - Each decision is a dated MADR-shaped concept in decisions/, not edited after merge except lifecycle metadata, superseded by later records, with a live index.

# GitOps

* [One Flux Kustomization per app, shared settings set once](2026-12-12-flux-kustomization-per-app.md) - The Talos cluster keeps one Flux Kustomization per app (ks.yaml beside the app's manifests); settings every app shares are patched in once by cluster-apps; everything else stays at Flux's defaults.

# Hosts

* [Machine-specific roles by host name; Proxmox tags for categories](2026-12-18-machine-roles-by-name-tags-for-categories.md) - A role for one particular VM is assigned by naming the host in the playbook; Proxmox tags only mark broad categories many VMs share (OS, cephfs-client, docker-data).
* [Proxmox node reboots live-migrate HA VMs](2026-12-21-node-reboots-migrate-ha-vms.md) - update_all puts each Proxmox node into HA maintenance mode before its reboot and takes it out once Ceph has recovered; the cluster's HA shutdown_policy is migrate (Terraform) for any other reboot.
* [One site playbook, and each host gets each role once](2026-12-21-one-site-playbook-each-role-once.md) - ansible/playbooks/site.yml runs every non-k3s playbook in order (Komodo keeps its own); no meta dependencies on shared roles; plays name their hosts explicitly, without exclusions, and never overlap where they share a role.
* [Playbooks are organised by host or host group, not by service](2026-12-18-playbooks-per-host-or-host-group.md) - A play names a host or host group and lists every role it needs; a shared service is a role added to each host's play; clusters (Proxmox, Ceph, k3s) keep one playbook per layer.
* [Traefik on each Docker host, in front of OMV's UI and plugins too](2026-12-18-traefik-on-each-docker-host.md) - Every Docker host runs its own Traefik from one Komodo stack in git, with per-host files (token, host routes) from Ansible; on omv it serves OMV's UI, its plugins and Docker apps; supersedes certbot plus the OMV RPC hook.
* [The Traefik stack owns its network](2026-12-19-traefik-stack-owns-its-network.md) - stacks/traefik declares the `traefik` network routed stacks join; Traefik leaves host networking and reaches host services at host.docker.internal.
* [Komodo follows git by polling](2026-12-19-komodo-gitops-by-polling.md) - stacks/komodo.toml declares Stacks and a 5-minute Procedure that applies it and redeploys changed Stacks; no webhooks, Komodo is LAN-only.
* [Ansible deploys Traefik on the Komodo host](2026-12-19-ansible-deploys-traefik-on-the-komodo-host.md) - On the komodo host the traefik role runs the stack itself, since Komodo's UI is behind that Traefik; other hosts keep the Komodo Stack.

# Security

* [Credentials that work from the internet live in AWS SSM Parameter Store](2026-12-12-internet-credentials-in-aws-parameter-store.md) - External Secrets reads every credential that works from the internet (Authentik's key too) from AWS SSM Parameter Store; its IAM key is loaded by hand.

# Storage

* [Ceph for critical data, Longhorn for cluster-local data](2026-12-21-storage-split-ceph-critical-longhorn-local.md) - Kubernetes uses Proxmox Ceph only for critical or large data (Immich, on a CephFS subvolume); Longhorn on each worker's NVMe and bare-metal disks is the default class; Gitea's repos back up to B2 through Longhorn; databases stay on local-path; everything not rebuildable has one off-site copy.
* [Longhorn backs up only volumes that opt in](2026-12-14-longhorn-backups-opt-in.md) - Only Longhorn volumes labelled into the backup recurring-job group go to B2; the monthly system backup keeps Longhorn's resources but no volume data; local snapshots still cover every volume.
* [One CephFS file system, and Proxmox keeps its defaults](2026-12-11-one-cephfs-proxmox-keeps-defaults.md) - Keep the single Proxmox-made CephFS with Proxmox's storage at its root; everything else goes under /volumes; no dedicated file system for Proxmox.
* [Every CephFS mount is a subvolume, grouped by data type](2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md) - Each non-Proxmox CephFS mount is one subvolume; groups are kinds of data (share, apps, csi), not consumers; access is granted per subvolume.
* [Backrest backs up the NAS's own mounts, chosen in its compose file](2026-12-20-backrest-backs-up-the-nas-mounts.md) - Backrest runs on omv as a Komodo stack and bind-mounts the NAS's CephFS mounts read-only, one per source; no cephx user of its own.
* [OpenMediaVault on one VM is the NAS](2026-12-17-one-nas-vm-for-shares-and-backups.md) - One OMV VM serves CephFS share subvolumes over SMB from its UI, with the trixie-backports kernel for aes256k mounts, subvolume mounts from Ansible and Backrest (restic to B2); supersedes the Kubernetes Samba pod.

# Networking

* [Remote admin access through UniFi Teleport](2026-12-20-remote-access-through-unifi-teleport.md) - The admin laptop reaches every VLAN and LAN DNS through UniFi Teleport on the gateway; no code, no inbound port.

# Proposed (not yet decided)

* [Proposed: Talos clusters managed by Omni from a small management cluster](2026-12-13-kubernetes-platform-and-hardware.md) - Draft: a single-node Talos management cluster in a Proxmox HA VM runs Omni, which manages a Talos prod cluster and an on-demand Talos dev cluster; k3s retired; Optiplex back to Proxmox/Ceph; 7050 Micro a bare-metal Talos worker; Mac mini a Proxmox node if it can be, else Pi 4 as a QDevice.

# Superseded and rejected

* [Rejected: Tailscale on the Proxmox hosts as a backup to Teleport](2026-12-20-tailscale-backup-rejected.md) - drafted, not adopted: Teleport alone is enough for non-critical remote access.
* [Superseded: Backrest is a Komodo stack on the NAS, reading its own read-only mounts](2026-12-18-backrest-komodo-stack-with-its-own-mounts.md) - replaced by [Backrest backs up the NAS's own mounts](2026-12-20-backrest-backs-up-the-nas-mounts.md) before `client.backup` was set up.
* [Superseded: OMV's web UI certificate comes from certbot on the NAS, imported through OMV's RPC](2026-12-18-omv-certificate-from-certbot-on-the-host.md) - replaced by [Traefik on each Docker host](2026-12-18-traefik-on-each-docker-host.md) once Docker apps (Backrest) and OMV's plugins on the NAS needed HTTPS too.
* [Superseded: Serve CephFS shares over SMB from a samba-container pod on Kubernetes](2026-12-12-smb-gateway-samba-container-on-kubernetes.md) - replaced by [OpenMediaVault on one VM is the NAS](2026-12-17-one-nas-vm-for-shares-and-backups.md) before it was deployed.
