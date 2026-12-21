# mgmt cluster: Talos

A single-node Talos cluster in a Proxmox HA VM that runs Omni ([`clusters/mgmt`](../../clusters/mgmt)). Terraform
builds the VM and owns its Talos config, upgrades and bootstrap (`module "talos_mgmt"` in [`talos.tf`](../../talos.tf), built on [`modules/talos_single_node`](../../modules/talos_single_node)), with the
`siderolabs/talos` provider. Omni can't manage the cluster it runs on, so this is the one cluster outside it.

The node's address is static: Terraform sets it on the VM's cloud-init drive, and the Image Factory `nocloud` image
reads it from there before Talos has a config, so nothing depends on a DHCP reservation. The node runs Talos's
default networking (Flannel, kube-proxy); with one node there is nothing for another CNI to add.

## Secrets

The cluster's PKI is a `talosctl gen secrets` bundle, SOPS-encrypted with the admin key (`secrets.enc.yaml`). Terraform
decrypts it ephemerally and passes it to the provider through write-only arguments, so no key or certificate is stored in
the Terraform state. Create it once, before the first apply, and keep a copy backed up offline:

```sh
talosctl gen secrets -o talos/mgmt/secrets.enc.yaml
sops -e -i talos/mgmt/secrets.enc.yaml
```

Never regenerate it for a running cluster: a new bundle is a new cluster identity.

## Access

talosconfig and kubeconfig aren't stored anywhere. Derive them from the bundle when needed:

```sh
talosctl gen config mgmt https://10.10.10.120:6443 --with-secrets <(sops -d talos/mgmt/secrets.enc.yaml) \
  --output-types talosconfig -o talosconfig
talosctl --talosconfig talosconfig -e 10.10.10.120 -n 10.10.10.120 kubeconfig
```

## Upgrades

- Talos: change `talos_version` in `talos.tf`. `talos_machine` upgrades the node to the new installer image.
- Kubernetes: change `kubernetes_version`. `talos_cluster` runs Talos's `upgrade-k8s`.
- Config: change a patch; `talos_machine` re-applies it.
