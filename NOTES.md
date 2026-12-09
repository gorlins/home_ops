# Admin notes

Misc admin notes

## Debugging nodes

To launch a shell on a node
```bash
kubectl debug node/talos-w3 -n kube-system -it --image=alpine --profile=sysadmin
```

## Add a talos node

Provision and boot new node.  If using DHCP make sure node is reflecting desired IP address before continuing.


Edit talconfig file, then:

```bash
task talos:generate-config
task talos:add-node IP=10.10.10.XYZ
```

## Convert talos node to secureboot

Make sure node has:
* TPM state drive (no pre-enrolled keys)
* EFI disk and bios UEFI
* Update url in talconfig.yaml to factory.talos.dev/installer-secureboot/HASH and `secureboot: true`
* install `task talos:upgrade-node IP=10.10.10.IP`
* Boot will likely fail
* Mount the secureboot ISO on node
* Reboot to ISO (will enroll keys)
* Reboot to firmware and enable secure boot
* Reboot into talos.  SECUREBOOT should show True

## Storage class migrations

Migrating PVC's from one storage class to another

https://github.com/BeryJu/korb

```bash
brew tap beryju/tap
brew install korb
```

Pause kustomization and scale deployment to 0 first, then proceed

```bash
export NS=portainer

# Check to ensure no pods are using PVC.  May need to evict errored out pods?
kubectl get pods -n $NS -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.volumes[*].persistentVolumeClaim.claimName}{"\n"}{end}'

# Migrate
korb --source-namespace $NS --new-pvc-namespace $NS --new-pvc-storage-class $NEW_SC --strategy copy-twice-name --timeout 360s pvc_claim_name

# If initial migration succeeds but errors after deleting the source, you can save it (look for original-claim-name-copy-123)
korb --source-namespace $NS --new-pvc-namespace $NS --new-pvc-storage-class $NEW_SC --strategy copy-twice-name --timeout 360s --new-pvc-name ORIGINAL_CLAIM_NAME TEMP_CLAIM_NAME
```

Push changes to git, resume kustomization

## CNPG

```bash
kubectl get cluster -n immich immich-database
kubectl-cnpg status -n immich immich-database
```


## Volume commands

```bash
talosctl get mounts
NODE           NAMESPACE   TYPE          ID          VERSION   SOURCE      TARGET          FILESYSTEM TYPE
10.10.10.118   runtime     MountStatus   EPHEMERAL   1         /dev/sda4   /var            xfs
10.10.10.118   runtime     MountStatus   u-data      1         /dev/sdb1   /var/mnt/data   xfs

talosctl get disks -n 10.10.10.118
NODE           NAMESPACE   TYPE   ID        VERSION   SIZE     READ ONLY   TRANSPORT   ROTATIONAL   WWID                                   MODEL           SERIAL                                            
10.10.10.118   runtime     Disk   nvme0n1   2         500 GB   false       nvme                     eui.000000000000000100a0752447507754   CT500P3PSSD8    240547507754

talosctl wipe disk nvme0n1 --drop-partition -n 10.10.10.118 
```

## Check a ceph cluster

```bash
kubectl get cephcluster -n rook-ceph-pve
```

## Check and fix a cnpg cluster

```bash
export N=immich
kubectl-cnpg status -n $N $N-postgres

# Scale down to 2
kubectl patch cluster $N-postgres -n $N --type merge -p '{"spec":{"instances": 2}}'
kubectl scale cluster $N-postgres --replicas=2 -n $N  

# Delete the bad pod
kubectl cnpg destroy -n $N  $N-postgres $N-postgres-6
kubectl delete pod $N-postgres-6 -n $N --grace-period=0 --force

# Scale back to 3
kubectl patch cluster $N-postgres -n $N --type merge -p '{"spec":{"instances": 3}}'
```

## To get SOPS decryption going in flux

```bash
# Load only the Flux key. age.key (SOPS_AGE_KEY_FILE) also holds the post-quantum infra key,
# which must never go into a cluster (see knowledge/gitops/secrets.md).
cat age.flux.key | kubectl create secret generic sops-age --namespace=flux-system --from-file=age.agekey=/dev/stdin
```

## Move Docker's data directory to its own disk

For any Docker host: every one keeps Docker's data directory on its own disk (nextcloud-aio first). The disk belongs to a holder VM
(`modules/proxmox/disk_holder`), so the VM can be rebuilt and the disk attached to its replacement. The AIO readme
recommends this for keeping the installation on a separate drive.

```sh
# 0. On the VM: check the disk in proxmox.tf is big enough, with room to grow.
sudo du -sh /var/lib/docker

# 1. terraform apply creates the holder VM (e.g. nextcloud-aio-data). Note its ID as HOLDER and the VM's as VMID.

# 2. On a Proxmox node: attach the holder's disk. The serial gives it a stable name in the VM.
qm set $VMID --scsi1 cephy:vm-$HOLDER-disk-0,discard=on,ssd=1,serial=docker-data

# 3. On the VM: format it, with a label so any OS can mount it by name.
sudo mkfs.ext4 -L docker-data /dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_docker-data

# 4. Stop the containers (for AIO, "Stop containers" in its interface first), then Docker itself.
sudo systemctl stop docker.socket docker.service

# 5. Copy, then swap the directories.
sudo mount LABEL=docker-data /mnt
sudo rsync -aHAXS --numeric-ids /var/lib/docker/ /mnt/
sudo umount /mnt
sudo mv /var/lib/docker /var/lib/docker.old && sudo mkdir /var/lib/docker
echo 'LABEL=docker-data /var/lib/docker ext4 defaults 0 2' | sudo tee -a /etc/fstab
# Docker must never start on the empty directory under the mount point.
sudo mkdir -p /etc/systemd/system/docker.service.d
printf '[Unit]\nRequiresMountsFor=/var/lib/docker\n' | sudo tee /etc/systemd/system/docker.service.d/data-disk.conf
sudo systemctl daemon-reload && sudo mount /var/lib/docker && sudo systemctl start docker

# 6. Start the containers and check the app. After a day of normal running:
sudo rm -rf /var/lib/docker.old
```

Never attach the disk to two running VMs. To hand it to a replacement VM, shut the old one down and detach it first
(`qm set $VMID --delete scsi1`; the disk stays with the holder).
