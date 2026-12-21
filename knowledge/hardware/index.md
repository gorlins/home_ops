# Hardware

* [Nodes](nodes.md) - Every machine in both clusters, with IPs, roles and disks
* [Proxmox](proxmox.md) - Hypervisor cluster, its Ceph storage, and the Terraform-built VM templates
* [Ansible](ansible.md) - How non-Talos hosts are configured, and the static + Proxmox-tag inventory
* [Terraform state](terraform-state.md) - State in a versioned Ceph RGW bucket, encrypted off-site copy on B2, and how to restore it
* [External services](external-services.md) - Cloudflare, Backblaze B2, AWS, GitHub
