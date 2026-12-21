# Ansible

Configures the hosts that aren't Talos: the Proxmox hosts, the backup server, the k3s cluster on MicroOS,
and the Debian/Ubuntu VMs. Talos nodes are managed with `talosctl` (`talos/`), not Ansible.

`ansible.cfg` stays at the repo root, so run everything from there:

```bash
ansible-galaxy collection install -r ansible/requirements.yaml
ansible-inventory --graph
ansible-playbook ansible/playbooks/k3s/site.yml
```

| Path | What |
|------|------|
| `inventory/00-static.yml` | Bare-metal hosts and groups that playbooks name directly |
| `inventory/10-pve.proxmox.yml` | Every running Proxmox VM, from the Proxmox API (`community.proxmox`) |
| `inventory/host_vars/`, `inventory/group_vars/` | Variables. `*.sops.yaml` files here are decrypted by the `community.sops` vars plugin |
| `proxmox.sops.yaml` | The Proxmox API token for the dynamic inventory and the `pve` role (not committed yet; see below) |
| `playbooks/`, `roles/` | Playbooks and local roles |

## Playbooks

`playbooks/site.yml` runs every playbook below except `update_all.yml` and `k3s/`, in order. Each also runs on its own.

```bash
ansible-playbook ansible/playbooks/site.yml --check --diff   # see what would change
ansible-playbook ansible/playbooks/site.yml --limit omv      # one host
```

| Playbook | What |
|----------|------|
| `playbooks/site.yml` | Everything: `proxmox.yml`, `ceph.yml`, `hosts.yml`, then `komodo.yml` |
| `playbooks/proxmox.yml` | Proxmox nodes (`pve`) and the backup server (`pbs`) |
| `playbooks/ceph.yml` | Ceph extras on the Proxmox nodes (`pve_ceph`): the dashboard and RGW. Run after `proxmox.yml`, which sets up nginx |
| `playbooks/hosts.yml` | Hosts outside any cluster or layer, one play per host or host group: base setup on every Debian/Ubuntu VM (`qemu_vm`, `common`), Nextcloud AIO's Caddy, and the OpenMediaVault NAS (`cephfs_client`, `omv`, `backrest`, on `omv`) |
| `playbooks/komodo.yml` | Komodo as one layer across its VMs: Core on `komodo`, Periphery as a systemd service on `komodo_agents` (VMs tagged `komodo-agent`, plus `omv`), Traefik's files (`traefik`) and Docker (`docker`, `docker_data_disk` on VMs tagged `docker-data`) on all of them. On `omv`, OMV installs Docker and the `docker` role only checks it (`docker_install: false`) |
| `playbooks/update_all.yml` | `apt full-upgrade` one host at a time, rebooting where needed. Proxmox nodes go first (`pve_upgrade`): each moves its HA VMs away in HA maintenance mode and waits for Ceph. Not in `site.yml`: it reboots hosts, so run it on purpose |
| `playbooks/k3s/` | The k3s cluster |

No host gets a role twice. Roles don't pull in other roles through `meta/main.yml` dependencies, except `partition`, which a role calls once per disk;
the play lists every role its hosts need. Each play names its hosts explicitly (a host,
a static group, or a tag group), without exclusions, and a role listed in more than one play (`docker`, `traefik`,
`komodo_periphery`) is only in plays whose hosts don't overlap: in `komodo.yml`, `komodo` and `komodo_agents`.

VMs that Terraform builds log in with the cloud-init user and password from `terraform_data_secrets.enc.yaml`
(`inventory/group_vars/tag_debian.yml`). A VM built by hand gets its `debian` or `ubuntu` tag in the Proxmox UI,
and its own `ansible_user` and `ansible_become_password` in `inventory/host_vars/<vm>.sops.yaml`.

## Inventory

Ansible reads `inventory/` in file-name order and merges it. A host that appears in both files (the `uk3s` VMs) is one host.

- **Static** (`00-static.yml`): machines Proxmox doesn't know about. The Proxmox hosts, `vault` (Proxmox Backup Server),
  `rpi` and `mini` sit in the `bare_metal` group.
- **Dynamic** (`10-pve.proxmox.yml`): running QEMU VMs, except templates and Talos. Each Proxmox tag becomes a group
  `tag_<tag>` (`-` becomes `_`), and all VMs are in `pve_vms`. `ansible_host` comes from the guest agent's LAN IPv4,
  or the VM is reached by name if there's no agent.

Tags are for broad categories that many VMs share (the OS, `cephfs-client`, `docker-data`): tag the VM in Proxmox, in `proxmox.tf`
for VMs Terraform builds, in the UI for the rest. A role for one particular machine (e.g. `omv`) is assigned by naming the host
in the playbook ([decision](../knowledge/decisions/2026-12-18-machine-roles-by-name-tags-for-categories.md)).

Without `proxmox.sops.yaml`, or while Proxmox is down, Ansible warns that it can't parse `10-pve.proxmox.yml` and
carries on with the static hosts. Lookups use paths relative to the repo root, so commands must run from there.

## Proxmox API token

Ansible uses one Proxmox API token for everything, separate from the Terraform one, in `ansible/proxmox.sops.yaml`.
Ansible is trusted like root on the Proxmox hosts (it already logs in as root over SSH), so the token gets the
built-in `Administrator` role on `/` rather than per-task privileges. What uses it:

| Used by | Needs at least |
|---------|----------------|
| Dynamic inventory (`inventory/10-pve.proxmox.yml`) | `PVEAuditor`, including `VM.GuestAgent.Audit` for guest-agent IPs |
| Node ACME domains and certificates (`roles/pve/tasks/acme.yml`) | `Sys.Modify` on `/` and `/nodes/<node>/certificates` |

On a Proxmox host:

```bash
pveum user add ansible@pve --comment "Ansible"
pveum acl modify / --users ansible@pve --roles Administrator
pveum user token add ansible@pve ansible --privsep 1
pveum acl modify / --tokens 'ansible@pve!ansible' --roles Administrator
```

Then create the credentials file from the template. `.sops.yaml` encrypts it to the infra age key:

```bash
cp ansible/proxmox.sops.yaml.example /tmp/p.yaml   # fill in the values
sops encrypt --filename-override ansible/proxmox.sops.yaml /tmp/p.yaml > ansible/proxmox.sops.yaml && rm /tmp/p.yaml
```

## Ceph RGW (S3)

`roles/pve_ceph` runs Ceph RGW on the Proxmox nodes (`ceph.yml`). S3 users and buckets aren't managed by it. See [`roles/pve_ceph/README.md`](roles/pve_ceph/README.md).

## Credentials from AWS Parameter Store

Credentials that work from the internet live in AWS SSM Parameter Store, not in SOPS
([Where secrets go](../knowledge/security/secret-inventory.md)). A role that needs one reads it on the controller with the
`aws` CLI (Brewfile) and your own AWS session, so sign in first (`aws sso login`, or `AWS_PROFILE`). Today `traefik`
does, for the Cloudflare DNS token.

## OpenMediaVault and HTTPS

The NAS (`omv`, named in `hosts.yml` and `komodo.yml`) serves its web UIs through the host's Traefik (`stacks/traefik`, deployed by
Komodo), which holds a wildcard certificate. `roles/omv` moves OMV's own UI to plain HTTP on port 8000 behind it, and
`roles/traefik` writes the per-host files: the Cloudflare token and the routes to OMV and its plugins
([why](../knowledge/decisions/2026-12-18-traefik-on-each-docker-host.md)). The earlier certbot role and its hook into
OMV's certificates were removed; `roles/omv` cleans their leftovers off the host.

## CephFS mounts

`roles/cephfs_client` mounts CephFS from the Proxmox Ceph cluster on VMs tagged `cephfs-client` (`hosts.yml`).
Each host mounts as its own cephx user, `client.<hostname>`, unless its vars set `cephfs_client_user`; `client.admin` is refused.
The key is read from the cluster on every run (`ceph auth print-key`, on the first Proxmox node), so it is never in git.
Create the user once on a Proxmox node before the first run. These are the caps `ceph fs authorize cephfs client.omv / rw`
would grant, but that command uses the cluster's preferred cipher, which is still the old `aes`:

```bash
ceph auth get-or-create client.omv mon 'allow r fsname=cephfs' mds 'allow rw fsname=cephfs' \
  osd 'allow rw tag cephfs data=cephfs' --key-type=aes256k
```

A host mounts the root by default. To mount subvolumes instead, list them in `cephfs_client_mounts` (target path in the
file system, mount point, and optionally `state: absent` to remove an old mount), and give the user caps for those paths
only; [`inventory/host_vars/omv.yaml`](inventory/host_vars/omv.yaml) has an example.

The kernel mount needs Linux 7.0+ on the client for an `aes256k` key, and the role fails early on an older kernel. A host on an
older kernel keeps an `aes` key until it's upgraded. On `omv` (Debian 13), the trixie-backports kernel provides it.

The keyring is read by `mount.ceph` in userspace too, so `ceph-common` must be 19.2.6+ or 20.2.4+. Debian trixie's own is Reef (18.2),
so on trixie the role installs it from Proxmox's `ceph-tentacle` repository, and it fails early if the installed version is too old.


## Komodo secrets

Core's secrets live in `inventory/host_vars/komodo.sops.yaml`. The agents' privileged onboarding key lives in
`inventory/group_vars/komodo_agents.sops.yaml`. Both use the infra key. The webhook secret, which works from the
internet, is read from Parameter Store instead (setup in [`stacks/README.md`](../stacks/README.md)). The variables are
listed in each role's `defaults/main.yml`. Nothing under `/etc/komodo` is generated on the host, so a rebuilt VM gets the same files.

To carry over an existing Core's secrets, which Mongo needs (they're in `/etc/komodo/compose.env` before this role
first runs, and in `secrets.env` after):

```bash
ssh komodo "sudo grep -hE '^KOMODO_(DATABASE_PASSWORD|INIT_ADMIN_PASSWORD|JWT_SECRET|AWS_[A-Z_]+)=.' \
    /etc/komodo/compose.env /etc/komodo/secrets.env 2>/dev/null" \
  | awk '{ i = index($0, "="); printf "%s: '\''%s'\''\n", tolower(substr($0, 1, i - 1)), substr($0, i + 1) }' \
  | sops encrypt --filename-override ansible/inventory/host_vars/komodo.sops.yaml --input-type yaml --output-type yaml \
  > ansible/inventory/host_vars/komodo.sops.yaml
sops ansible/inventory/host_vars/komodo.sops.yaml   # check it, then commit
```

For a new Core, write the file with `sops` and fill in random values. For the agents, create a privileged onboarding
key in the Komodo UI (Settings > Onboarding) and save it as `komodo_periphery_onboarding_key` in
`group_vars/komodo_agents.sops.yaml`.

All are LAN-only. To revoke: change the JWT and webhook secrets and restart Core; delete the onboarding key in the
Komodo UI; change the database password in Mongo first, then here.
