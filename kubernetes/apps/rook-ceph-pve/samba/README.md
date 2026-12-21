# samba: SMB shares of CephFS subvolumes

> **Not deployed, kept as a reference.** The NAS is an OpenMediaVault VM instead
> ([decision](../../../../knowledge/decisions/2026-12-17-one-nas-vm-for-shares-and-backups.md)): it needed backups and a
> UI on the same machine, and a NIC on the Home VLAN. This app shows how to run Samba from CephFS with no host at all,
> the way Ceph's `smb` module does, if that is wanted again.

Serves subvolumes from the `share` group of the Proxmox CephFS over SMB, with nothing to manage on a host. It is the
same container and config tool that Ceph's own `smb` mgr module deploys under cephadm, which Proxmox doesn't have:

- **Container:** `quay.io/samba.org/samba-server` from the Samba project's
  [samba-container](https://github.com/samba-in-kubernetes/samba-container), run by app-template as one pod.
- **Config:** [sambacc](https://github.com/samba-in-kubernetes/sambacc) builds Samba's whole config, users and
  groups from [`config.json`](config.json) (shares, in git) and `users.json` (users, in the SOPS secret) on every
  start. Samba keeps nothing between restarts, so a new pod on any node is the same gateway.
- **CephFS access:** Samba's `vfs_ceph_new` module talks to Ceph through libcephfs as `client.smb`. Nothing is
  mounted on the node, so the Talos kernel (6.18, too old for aes256k keys) doesn't matter; libcephfs in the image
  (Ceph 21) reads aes256k keys. The share options copy what Ceph's smb module generates
  (`acl_xattr ceph_snapshots ceph_new`, NT ACLs in the `user.NTACL` xattr, `kernel share modes = no`).
- **Monitors:** an init container writes `ceph.conf` from Rook's `rook-ceph-mon-endpoints` ConfigMap, as Rook's
  toolbox does, so the monitor addresses aren't repeated here. That is why the app lives in the `rook-ceph-pve`
  namespace: a pod can only mount ConfigMaps from its own.
- **Network:** a Cilium LoadBalancer IP (`10.10.10.5`) on Cluster Public, named `kingsley.<domain>` in LAN DNS by
  k8s-gateway. Devices on the Home VLAN reach it only if the gateway routes TCP 445 to that address
  (`knowledge/networking/lan.md`). SMB 3 only, no NetBIOS, no guest access.
- **Placement and failover:** one replica (two smbd without CTDB would hand out conflicting locks), on the Talos worker
  VMs only, which sit on the Ceph hosts; never the bare-metal `talos-opti`. If its node dies, the pod starts on another
  worker after 30 s and clients reconnect. SMB is down while the Talos cluster is.

## One-time setup

1. **Create the subvolume** in the Ceph dashboard: File Systems → `cephfs` → Subvolumes, group `share`, name `files`
   (or any name), with a quota. Note its path (shown in the dashboard, or `ceph fs subvolume getpath cephfs files share`),
   which looks like `/volumes/share/files/<uuid>`, and put it in `config.json` as the share's `path`.
2. **Create the cephx user** on a Proxmox node (the dashboard can't pick the key type):

   ```sh
   ceph auth get-or-create client.smb mon 'allow r fsname=cephfs' \
     mds 'allow r fsname=cephfs, allow rw fsname=cephfs path=/volumes/share' \
     osd 'allow rw tag cephfs data=cephfs' --key-type=aes256k
   ```

   `vfs_ceph_new` always mounts the file system's root (`ceph_mount(mnt, NULL)`, with no option for a subpath) and
   then opens each share's path, and the MDS checks read access on `/` for that first getattr. So the user needs read
   access to the root's metadata (`allow r`); it can write only under `/volumes/share`. SMB users never get this: Samba
   keeps each of them inside their share. Its OSD caps cover the whole data pool, as for every CephFS client here
   (`knowledge/storage/cephfs.md`). Ceph's own smb module grants `rw` on `/`.
   TODO: once the Talos nodes run Linux 7.0+ (Talos 1.15), a kernel mount of `/volumes/share` through a Ceph CSI static
   PV would drop the root `r` (see the decision record).
3. **Fill in the secret:** `sops edit kubernetes/apps/rook-ceph-pve/samba/secret.sops.yaml`.
   - `ceph.client.smb.keyring`: the output of `ceph auth get client.smb`, without the `caps` lines.
   - `users.json`: one entry per person, each with a fixed `uid` (files on CephFS are owned by it) and the NT hash of
     their password, and every user in the `smbusers` group. The hash is the hex MD4 of the UTF-16LE password:

     ```sh
     read -rs PW; printf '%s' "$PW" | iconv -t UTF-16LE | openssl dgst -md4 -provider legacy -provider default -r | cut -d' ' -f1
     ```

     sambacc also takes `"password"` in plain text instead of `"nt_hash"`. The hash isn't safer for SMB itself
     (it logs in just like the password) but doesn't reveal a password that may be reused elsewhere.
4. **Turn it on:** uncomment `./samba/ks.yaml` in [`../kustomization.yaml`](../kustomization.yaml) and push.
5. **Check:** `smbclient //kingsley.<domain>/files -U <user> -c ls`. If Samba can't connect to Ceph, its log
   (`kubectl -n rook-ceph-pve logs deploy/samba`) shows the libcephfs error; `kubectl -n rook-ceph-pve exec deploy/samba -- rpm -q libcephfs2`
   shows the client version (20.2.4+ or 21.x reads aes256k keys).

## Changing shares and users

- **New share:** create a subvolume in `share` (step 1), add an entry under `shares` in `config.json` and its name to
  `configs.gateway.shares`, and push. Reloader restarts Samba when the ConfigMap or Secret changes.
- **New user or password:** edit `users.json` in the secret.
- **Previous Versions:** `ceph_snapshots` shows the subvolume's CephFS snapshots in Windows' Previous Versions tab.
  Add a snapshot schedule to the subvolume in the dashboard to have some.

## Later

- **Active Directory:** sambacc can join a domain (`"security": "ads"` plus a join secret; see sambacc's
  `examples/addc.json`), as Ceph's smb module does for `auth_mode: active-directory`. Users would then come from the
  domain instead of `users.json`.
- **macOS niceties:** adding `fruit streams_xattr` to `vfs objects` gives Time Machine support and Finder metadata.
- **Image pinning:** the `latest` tag floats. Pin a digest once one can be read from quay.io, so Renovate tracks it.
