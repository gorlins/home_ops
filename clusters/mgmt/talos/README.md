# mgmt cluster: Talos

A single-node Talos cluster in a Proxmox HA VM that runs Omni ([`clusters/mgmt`](..)). Terraform
builds the VM and owns its Talos config, upgrades and bootstrap ([`talos.tf`](../../../talos.tf): the VM from [`modules/proxmox/talos_vm`](../../../modules/proxmox/talos_vm), the cluster from [`modules/talos_cluster`](../../../modules/talos_cluster)), with the
`siderolabs/talos` provider. Omni can't manage the cluster it runs on, so this is the one cluster outside it.

The node's address is static, `10.10.10.<VM ID>`; the VM ID is the lowest free one when the VM is created, so read
both with `terraform output talos_mgmt_ip`. Terraform sets the address on the VM's cloud-init drive, and the Image Factory `nocloud` image
reads it from there before Talos has a config, so nothing depends on a DHCP reservation. The node runs Talos's
default networking (Flannel, kube-proxy); with one node there is nothing for another CNI to add.

It shares nothing with the prod cluster's talhelper config elsewhere in `talos/`: the config is Talos's defaults plus
the few settings a single node needs, inline in `talos.tf`, and the image has only the QEMU guest agent.

## Secrets

The cluster's PKI is a `talosctl gen secrets` bundle, SOPS-encrypted with the admin key (`secrets.enc.yaml`). Terraform
decrypts it ephemerally and passes it to the provider through write-only arguments, so no key or certificate is stored in
the Terraform state. Create it once, before the first apply, and keep a copy backed up offline:

```sh
talosctl gen secrets -o clusters/mgmt/talos/secrets.enc.yaml
sops -e -i clusters/mgmt/talos/secrets.enc.yaml
```

Never regenerate it for a running cluster: a new bundle is a new cluster identity.

## Access

talosconfig and kubeconfig aren't stored anywhere. Derive them from the bundle when needed:

```sh
IP=$(terraform output -raw talos_mgmt_ip)
talosctl gen config mgmt https://$IP:6443 --with-secrets <(sops -d clusters/mgmt/talos/secrets.enc.yaml) \
  --output-types talosconfig -o talosconfig
talosctl --talosconfig talosconfig -e $IP -n $IP kubeconfig
```

## Upgrades

- Talos: change `talos_mgmt_version` in `talos.tf`. `talos_machine` upgrades the node to the installer at that version; the VM itself is untouched.
- Kubernetes: change `kubernetes_version`. `talos_cluster` runs Talos's `upgrade-k8s`.
- Config: change a patch; `talos_machine` re-applies it.
