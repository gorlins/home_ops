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

* [One CephFS file system, and Proxmox keeps its defaults](2026-12-11-one-cephfs-proxmox-keeps-defaults.md) - Keep the single Proxmox-made CephFS with Proxmox's storage at its root; everything else goes under /volumes; no dedicated file system for Proxmox.
* [Every CephFS mount is a subvolume, grouped by data type](2026-12-11-cephfs-mounts-are-subvolumes-grouped-by-data-type.md) - Each non-Proxmox CephFS mount is one subvolume; groups are kinds of data (share, apps, csi), not consumers; access is granted per subvolume.

# Kubernetes

* [Omni runs from Sidero's Helm chart on the management cluster, not as a Komodo stack](2026-12-21-omni-from-sideros-helm-chart.md) - Flux installs Omni and its own Dex from Sidero's Helm chart on the mgmt Talos cluster; stacks/omni retires once that runs.

# Proposed (not yet decided)

* [Proposed: Talos clusters managed by Omni from a small management cluster](2026-12-13-kubernetes-platform-and-hardware.md) - Draft: a single-node Talos management cluster in a Proxmox HA VM runs Omni, which manages a Talos prod cluster and an on-demand Talos dev cluster; k3s retired; Optiplex back to Proxmox/Ceph; 7050 Micro a bare-metal Talos worker; Mac mini a Proxmox node if it can be, else Pi 4 as a QDevice.

# Superseded and rejected

None yet.
