# disk_holder

A Proxmox VM that only owns data disks: no OS, never started, protected from deletion. Another VM attaches its
disks, so that VM can be rebuilt from scratch without touching the data. See "Example: Attached disks" in the
[bpg/proxmox VM docs](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_vm)
(experimental there).

A VM built by Terraform attaches a disk with `disk { path_in_datastore = ... }`. A hand-built VM attaches it with
`qm set`; see `NOTES.md`, "Move Docker's data directory to its own disk".

Never attach a disk to two running VMs at once: it corrupts the file system.
