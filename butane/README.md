# Butane configs (Fedora CoreOS)

Butane templates for Fedora CoreOS VMs. Terraform ([`coreos.tf`](../coreos.tf)) fills them in with `templatefile()`,
the [poseidon/ct](https://registry.terraform.io/providers/poseidon/ct/latest/docs) provider converts them to Ignition,
and the result goes to the VM as a cloud-init vendor snippet on the `cephfs` datastore, as
[Fedora's Proxmox guide](https://docs.fedoraproject.org/en-US/fedora-coreos/provisioning-proxmoxve/) does with `--cicustom vendor=`.
Ignition runs only on a VM's first boot: changing a template later changes nothing on a running VM.

Never put a secret in a template. The rendered Ignition is stored in the snippet file and in Terraform state.

## fcos-test: CephFS with an aes256k key, without ceph-common

`fcos-test` is a throwaway VM. It checks that Fedora CoreOS can mount CephFS as a user with an aes256k key before
komodo and nextcloud-aio move to it. CoreOS has a 7.x kernel, which reads aes256k keys, but no `mount.ceph`,
so the key goes to the kernel directly with the `secret=` mount option.

1. `terraform apply` builds the image and the VM.
   On first boot the VM layers `qemu-guest-agent` with rpm-ostree; once Proxmox shows the VM's IP, the agent is up
   (`systemctl status layer-qemu-guest-agent qemu-guest-agent` on the VM shows how it went).
2. On a Proxmox node, create a read-only test user and note the values the mount needs:

   ```sh
   ceph auth get-or-create client.fcos-test mon 'allow r fsname=cephfs' mds 'allow r fsname=cephfs' \
     osd 'allow r tag cephfs data=cephfs' --key-type=aes256k
   ceph fsid
   ceph mon dump | grep -E '^[0-9]+:'   # monitor IPs
   ceph auth print-key client.fcos-test # the key, for step 3
   ```

3. On the VM (`ssh core@fcos-test`), with `FSID` and `MONS` (monitor IPs joined with `/`) filled in, mount it.
   `read -rs` keeps the key out of the shell history:

   ```sh
   read -rs KEY
   sudo mount -t ceph "fcos-test@${FSID}.cephfs=/" /var/mnt/test -o "mon_addr=${MONS},secret=${KEY}"
   ls /var/mnt/test
   grep ceph /proc/mounts   # the key itself must not show here
   sudo umount /var/mnt/test
   ```

   If the new device syntax fails, try the old one:
   `sudo mount -t ceph "${MON1}:6789:/" /var/mnt/test -o "name=fcos-test,secret=${KEY}"`.

4. Report what worked. Then clean up: `ceph auth del client.fcos-test`, and set `fcos_enabled = false` again.

The mount test was never run: the Docker hosts went to Ubuntu before it was needed (`knowledge/hardware/proxmox.md`).

## What fcos-test taught us (2026-12)

- **Ignition won't replace an existing file.** Something on the Proxmox image writes `/etc/hostname` before Ignition's
  files stage, so writing it needs `overwrite: true`. Without that, Ignition fails and the VM sits in the initrd
  emergency shell.
- **That emergency shell is locked.** CoreOS has no root password, so the shell can't be used, and the console only
  shows the tail of the log. To read the whole first-boot journal, have Proxmox write Ignition's journal port to a file,
  then boot the VM again (Ignition retries until a first boot succeeds):

  ```sh
  qm set $VMID --args "-chardev file,id=ignj,path=/root/fcos-ign.log -device virtio-serial-pci,id=ignser -device virtserialport,bus=ignser.0,chardev=ignj,name=com.coreos.ignition.journal"
  qm stop $VMID && qm start $VMID
  grep -iE 'error|critical|failed' /root/fcos-ign.log
  ```

  The file is JSON, one journal entry per line. Rebuild the VM afterwards, which also drops the `args`.
- **No QEMU guest agent in the image.** The template layers `qemu-guest-agent` on first boot with
  `rpm-ostree install --apply-live`, so Proxmox gets IPs and clean shutdowns without an extra reboot.
- **Ignition gets the config from cloud-init vendor data.** Ignition's `proxmoxve` provider skips the `#cloud-config`
  user data that Proxmox builds from the SSH keys and reads `vendor-data` instead.
- **Changing the template doesn't change a running VM.** Ignition runs once, and Terraform sees no change either,
  because the snippet's file ID stays the same. Applying a change means rebuilding the VM, and a VM that keeps state on
  its own disk needs that disk moved off first. That is why the stateful Docker hosts went to Ubuntu.
