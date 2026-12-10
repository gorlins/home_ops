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

| Playbook | What |
|----------|------|
| `playbooks/bare_metal.yml` | Proxmox nodes (`pve`, `pve_ceph`) and the backup server (`pbs`) |
| `playbooks/update_all.yml` | `apt full-upgrade` one host at a time, rebooting where needed. Proxmox nodes go first (`pve_upgrade`) and wait for Ceph |
| `playbooks/vms.yml` | Debian/Ubuntu VMs (`qemu_vm`, `common`), Nextcloud AIO's Caddy, CephFS mounts, and Docker data disks (`docker_data_disk`, hosts tagged `docker-data`) |
| `playbooks/k3s/` | The k3s cluster |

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

To put a VM in a group, tag it in Proxmox: in `proxmox.tf` for VMs Terraform builds, in the UI for the rest.

Without `proxmox.sops.yaml`, or while Proxmox is down, Ansible warns that it can't parse `10-pve.proxmox.yml` and
carries on with the static hosts. Lookups use paths relative to the repo root, so commands must run from there.

## Proxmox API token

Ansible uses one Proxmox API token for everything, separate from the Terraform one, in `ansible/proxmox.sops.yaml`.
It gets the read-only `PVEAuditor` role plus a small custom role, `AnsibleModify`, for what Ansible changes.
Add a privilege to `AnsibleModify` (and a row below) when a new task needs it.

| Used by | Privileges |
|---------|------------|
| Dynamic inventory (`inventory/10-pve.proxmox.yml`) | `PVEAuditor`, which includes `VM.GuestAgent.Audit` (`VM.Monitor` on Proxmox VE 8) for guest-agent IPs |
| Node ACME domains and certificates (`roles/pve/tasks/acme.yml`) | `Sys.Modify` on `/` (node config) and `/nodes/<node>/certificates` |

On a Proxmox host:

```bash
pveum role add AnsibleModify --privs "Sys.Modify"
pveum user add ansible@pve --comment "Ansible (inventory and node config)"
pveum acl modify / --users ansible@pve --roles PVEAuditor,AnsibleModify
pveum user token add ansible@pve ansible --privsep 1
pveum acl modify / --tokens 'ansible@pve!ansible' --roles PVEAuditor,AnsibleModify
```

To change the privileges later: `pveum role modify AnsibleModify --privs "<full list>"`. If `ansible-inventory --host <vm>`
shows no `ansible_host`, check that `PVEAuditor` includes `VM.GuestAgent.Audit` with `pveum role list`.

Then create the credentials file from the template. `.sops.yaml` encrypts it to the infra age key:

```bash
cp ansible/proxmox.sops.yaml.example /tmp/p.yaml   # fill in the values
sops encrypt --filename-override ansible/proxmox.sops.yaml /tmp/p.yaml > ansible/proxmox.sops.yaml && rm /tmp/p.yaml
```

## CephFS mounts

`roles/cephfs_client` mounts CephFS from the Proxmox Ceph cluster on VMs tagged `cephfs-client` (`vms.yml`).
Each host mounts as its own cephx user, `client.<hostname>`, unless its vars set `cephfs_client_user`; `client.admin` is refused.
The key is read from the cluster on every run (`ceph auth print-key`, on the first Proxmox node), so it is never in git.
Create the user once on a Proxmox node before the first run. These are the caps `ceph fs authorize cephfs client.omv / rw`
would grant, but that command uses the cluster's preferred cipher, which is still the old `aes`:

```bash
ceph auth get-or-create client.omv mon 'allow r fsname=cephfs' mds 'allow rw fsname=cephfs' \
  osd 'allow rw tag cephfs data=cephfs' --key-type=aes256k
```

The kernel mount needs Linux 7.0+ on the client for an `aes256k` key. A host on an older kernel keeps an `aes` key until it's upgraded.

The keyring is read by `mount.ceph` in userspace too, so `ceph-common` must be 19.2.6+ or 20.2.4+. Debian trixie's own is Reef (18.2),
so on trixie the role installs it from Proxmox's `ceph-tentacle` repository, and it fails early if the installed version is too old.

