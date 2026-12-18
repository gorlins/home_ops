Every decision in force that has its own record, one line each with its outcome. Read this to know what is decided now;
open a record only for its reasoning. Older decisions are still inline in their topic's `# Decisions` section.
How to add one: [Recording decisions](../okf/decision-records.md).

# OKF practice

* [Merge to main counts as verification](2026-12-11-merge-to-main-counts-as-verification.md) - Nothing agent-written merges without the owner's sign-off recorded as a verified event on the branch, enforced by CI; so everything on main is verified.
* [Verify decisions, not files](2026-12-11-verify-decisions-not-files.md) - The unit of explicit human review is the decision (its own record), not the topic file; facts the repo shows are checked against config.
* [Record decisions as immutable records](2026-12-11-immutable-decision-records.md) - Each decision is a dated MADR-shaped concept in decisions/, not edited after merge except lifecycle metadata, superseded by later records, with a live index.

# GitOps

* [One Flux Kustomization per app, shared settings set once](2026-12-12-flux-kustomization-per-app.md) - The Talos cluster keeps one Flux Kustomization per app (ks.yaml beside the app's manifests); settings every app shares are patched in once by cluster-apps; everything else stays at Flux's defaults.

# Security

* [Credentials that work from the internet live in AWS SSM Parameter Store](2026-12-12-internet-credentials-in-aws-parameter-store.md) - External Secrets reads every credential that works from the internet (Authentik's key too) from AWS SSM Parameter Store; its IAM key is loaded by hand.

# Storage

* [Longhorn backs up only volumes that opt in](2026-12-14-longhorn-backups-opt-in.md) - Only Longhorn volumes labelled into the backup recurring-job group go to B2; the monthly system backup keeps Longhorn's resources but no volume data; local snapshots still cover every volume.
* [One CephFS file system, and Proxmox keeps its defaults](2026-12-11-one-cephfs-proxmox-keeps-defaults.md) - Keep the single Proxmox-made CephFS with Proxmox's storage at its root; everything else goes under /volumes; no dedicated file system for Proxmox.
* [Every CephFS mount is a subvolume, grouped by data type](2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md) - Each non-Proxmox CephFS mount is one subvolume; groups are kinds of data (share, apps, csi), not consumers; access is granted per subvolume.
* [Serve CephFS shares over SMB from a samba-container pod on Kubernetes](2026-12-12-smb-gateway-samba-container-on-kubernetes.md) - SMB shares of `share` subvolumes come from samba-server + sambacc in Kubernetes (the Talos worker VMs today), through vfs_ceph_new as client.smb (rw on the `share` group); no NAS VM.
* Draft: [Proposed: OpenMediaVault on one VM is the NAS](2026-12-17-one-nas-vm-for-shares-and-backups.md) - would supersede the pod record: one OMV VM with the Proxmox kernel, CephFS subvolume mounts from Ansible, shares in OMV's UI and Backrest (restic to B2); Ubuntu + Cockpit as fallback. Awaiting the owner's choice.

# Superseded and rejected

None yet.
