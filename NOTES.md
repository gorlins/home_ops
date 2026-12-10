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

Every Docker host keeps Docker's data directory on its own disk (serial and label `docker-data`), so it can be handed to
a rebuilt VM. The AIO readme recommends this for keeping the installation on a separate drive. The `docker_data_disk`
role (`vms.yml`, VMs tagged `docker-data`) formats a blank disk and mounts it at `/var/lib/docker`.

First give the VM the disk and the `docker-data` tag. A Terraform VM has both in `proxmox.tf`: `terraform plan` must show
it updated in place, never replaced. For a hand-built VM, tag it in the Proxmox UI and add the disk on a Proxmox node:
`pvesh set /nodes/$NODE/qemu/$VMID/config --scsi1 cephy:64,discard=on,ssd=1,serial=docker-data`.

Then, one host at a time (for Nextcloud AIO, stop its containers in the AIO interface first):

```sh
sudo systemctl stop docker.socket docker.service                 # 1. stop Docker
sudo mv /var/lib/docker /var/lib/docker.pre-disk                   # 2. set the old data aside
ansible-playbook ansible/playbooks/vms.yml --limit <vm> --tags docker_data_disk --skip-tags docker_start  # 3. mount
sudo rsync -aHAXS --numeric-ids /var/lib/docker.pre-disk/ /var/lib/docker/   # 4. copy the data onto it
ansible-playbook ansible/playbooks/vms.yml --limit <vm>            # 5. (from the repo) starts Docker; then the containers
```

Step 3 runs only the `docker_data_disk` role, without its last task, which keeps Docker running; no other role in
`vms.yml` touches Docker. Step 5 is the normal run, which starts Docker again. Check the apps; after a day of normal
running, delete `/var/lib/docker.pre-disk`. The role refuses to mount over a
`/var/lib/docker` that still holds data, so skipping step 2 fails safely.

To hand the disk to a replacement VM, shut both down and reassign it: in the Proxmox UI, select the disk under the old
VM's Hardware, then Disk Action > Reassign Owner; or `qm disk move $OLD scsi1 --target-vmid $NEW --target-disk scsi1`.
Never attach it to two running VMs. Deleting or replacing a VM deletes the disks it owns, including a Terraform-driven
replacement: move the disk off first.

## Certificates for the Proxmox VIP names

`pve.<domain>` and `ceph.<domain>` point at a keepalived VIP that any Proxmox node can hold (`pve` role, `tasks/vip.yml`),
so every node's certificate must carry both names. This is set by hand once per node, not by Ansible (no raw `pvenode`
commands in the roles). Proxmox renews the certificates itself afterwards.

In the UI, for each of pve-1, pve-2, pve-3: **Node > System > Certificates > ACME**, check the account is `soybagel`,
then **Add** the domains below with challenge type DNS and plugin `soybagel-com`, and click **Order Certificates Now**.

- `pve-N.<domain>` and `ceph-N.<domain>` (already there)
- `pve.<domain>`
- `ceph.<domain>`

Or the same from a shell on the node (pve-3 already has these; use indexes after the existing ones):

```sh
pvenode config set --acmedomain2 pve.soybagel.com,plugin=soybagel-com --acmedomain3 ceph.soybagel.com,plugin=soybagel-com
pvenode acme cert order --force
systemctl restart nginx   # nginx reads the certificate only at start
```

Check: `openssl x509 -in /etc/pve/local/pveproxy-ssl.pem -noout -ext subjectAltName`.
