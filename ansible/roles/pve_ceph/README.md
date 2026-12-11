# pve_ceph

Ceph extras on the Proxmox nodes: the dashboard module, and Ceph RGW (S3). The Ceph cluster itself is created and
managed by Proxmox (`pveceph`). Proxmox has no tooling for RGW and doesn't support it, so this role does what
cephadm would do on a plain Ceph cluster. Run it with `ansible-playbook ansible/playbooks/ceph.yml`,
after `proxmox.yml`: the `pve` role installs the nginx and the certificates this role's sites use.

## RGW

| What | Where |
|------|-------|
| Daemon | `ceph-radosgw@rgw.<node>` on every node in `pve_ceph_rgw_hosts` (default: all Proxmox nodes), cephx user `client.rgw.<node>` |
| Listens on | `127.0.0.1:7480` for nginx, and `<Ceph public address>:7480` for the dashboard on the active mgr (plain HTTP) |
| S3 endpoint | `https://ceph.<domain>:7443` (the Proxmox VIP), or `https://ceph-N.<domain>:7443` for one node. nginx with the node's Proxmox certificate, which carries both names. Use path-style addressing |
| Settings | Monitors' config database (`ceph config get client.rgw.<node>`), from `pve_ceph_rgw_config` |
| Keyring | `/etc/ceph/ceph.client.rgw.<node>.keyring`, read from the cluster on every run; its path is passed by a systemd drop-in |
| Pools | Created by RGW on first start: `.rgw.root` and `default.rgw.*`, on the default replicated rule |

Every node's RGW serves the same data (one zone, `default`), so a client can use any node. `ceph.<domain>` follows the
keepalived VIP of the `pve` role, so it moves to another node when the holder fails. keepalived checks nginx, not radosgw:
if only radosgw dies on the VIP holder, S3 there fails until it restarts.

Why it looks like this:

- **No `[client.rgw.*]` sections in `ceph.conf`.** `/etc/pve/ceph.conf` is shared by every node, and anything in it
  overrides the config database. The role removes the managed nodes' sections and warns about any other RGW section.
- **Keyring in `/etc/ceph`, not `/etc/pve/priv`.** Proxmox's `ceph.conf` points `[client]` keyrings at `/etc/pve/priv`,
  which the `ceph` user radosgw runs as can't read.
- **TLS in nginx.** The nodes already run nginx with a trusted certificate for the web UI (`pve` role), and beast would
  need its own copy of the certificate and key, readable by `ceph`.
- **New cephx keys are aes256k** (`pve_ceph_rgw_key_type`); radosgw is a userspace client on the Proxmox Ceph release.
  An existing user keeps its key. After rotating a key with Proxmox's helper, run the role again to write it out.

### Users and buckets

Not managed here: the role sets RGW up with a vanilla configuration and leaves its contents alone. Create S3 users and
buckets by hand (`radosgw-admin user create`, any S3 client) or from another role. RGW generates each user's S3 keys,
which never go in git.

### Dashboard

When the dashboard mgr module is on, the role runs `ceph dashboard set-rgw-credentials` (which makes an RGW user
`dashboard`) whenever the key the dashboard holds isn't that user's, and turns on its Object Gateway pages. Set
`pve_ceph_rgw_dashboard: false` to leave the dashboard alone.

The dashboard's zonegroup and multisite pages run `radosgw-admin` as the `ceph` user, which can't read Proxmox's
`/etc/pve/ceph.conf`; the role gives `ceph-mgr` the `www-data` group with a systemd drop-in so it can.

### Checking it

Read-only:

```bash
systemctl status 'ceph-radosgw@*'
ceph -s                                # services: rgw: N daemons active
ceph config dump | grep rgw
radosgw-admin zone get | jq '.name, .domain_root'
curl -s https://ceph.<domain>:7443/   # anonymous ListAllMyBuckets XML
```
