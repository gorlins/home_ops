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

4. Report what worked. Then clean up: `ceph auth del client.fcos-test`, and delete `module.fcos_test`
   and its snippet from `coreos.tf` and this template.
