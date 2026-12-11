# Fedora CoreOS on Proxmox: the image, Butane rendered to Ignition, and a test VM. Turned off: the Docker hosts went
# to Ubuntu instead (knowledge/hardware/proxmox.md), and this is kept as working groundwork in case the k3s nodes move
# to CoreOS. What the test VM taught us is in butane/README.md. Set fcos_enabled = true to build the image and VM.
#
# Turning it off destroys fcos-test and deletes the image file; the VM has no data disk.

locals {
  fcos_enabled = false

  # Stable stream, proxmoxve platform: https://builds.coreos.fedoraproject.org/streams/stable.json
  # (architectures.x86_64.artifacts.proxmoxve). The checksum is the *uncompressed* image's.
  fcos = {
    version           = "45.20261118.3.1"
    uncompressed_sha  = "6cc04133532080f6cd1c292a16790596fde9037734a8a91599abf3eda816896d"
    file_name         = "fedora-coreos-45.20261118.3.1-proxmoxve.x86_64.qcow2"
    proxmox_fs_import = "/mnt/pve/${local.shared_fs}/import"
  }
}

# Fedora publishes the Proxmox image only as .qcow2.xz, and proxmox_download_file can't decompress xz
# (gz, lzo, zst and bz2 only), so the template node downloads and unpacks it over SSH instead.
# TODO: replace with proxmox_download_file (decompression_algorithm = "xz") once bpg/proxmox supports xz.
resource "terraform_data" "fcos_image" {
  count = local.fcos_enabled ? 1 : 0

  input = {
    node = local.template_node
    path = "${local.fcos.proxmox_fs_import}/${local.fcos.file_name}"
    url  = "https://builds.coreos.fedoraproject.org/prod/streams/stable/builds/${local.fcos.version}/x86_64/${local.fcos.file_name}.xz"
    sha  = local.fcos.uncompressed_sha
  }

  # BatchMode makes ssh fail instead of waiting on a host-key or password prompt, which Terraform hides (and then
  # Ctrl-C can't stop it). Curl gives up if the download stalls; the checksum catches a partial file either way.
  provisioner "local-exec" {
    command = <<-EOT
      ssh -o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=30 root@${self.input.node} 'set -eu
        f=${self.input.path}
        if ! echo "${self.input.sha}  $f" | sha256sum -c --status 2>/dev/null; then
          curl -fsSL --speed-limit 10000 --speed-time 60 ${self.input.url} | xz -d > "$f.tmp"
          echo "${self.input.sha}  $f.tmp" | sha256sum -c
          mv "$f.tmp" "$f"
        fi'
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = "ssh -o BatchMode=yes -o ConnectTimeout=15 root@${self.input.node} rm -f ${self.input.path}"
  }
}

locals {
  fcos_image_id = "${local.shared_fs}:import/${local.fcos.file_name}"
}

# Throwaway VM that tests a CephFS mount with an aes256k key and no mount.ceph (butane/README.md).
data "ct_config" "fcos_test" {
  count = local.fcos_enabled ? 1 : 0

  content = templatefile("${path.module}/butane/fcos-test.bu.tftpl", {
    hostname = "fcos-test"
    ssh_keys = local.user_account.keys
  })
  strict = true
}

resource "proxmox_virtual_environment_file" "fcos_test_ignition" {
  count = local.fcos_enabled ? 1 : 0

  node_name    = local.template_node
  datastore_id = local.shared_fs
  content_type = "snippets"

  source_raw {
    file_name = "fcos-test.ign"
    data      = data.ct_config.fcos_test[0].rendered
  }
}

module "fcos_test" {
  source     = "./modules/proxmox/vm_from_image"
  count      = local.fcos_enabled ? 1 : 0
  depends_on = [terraform_data.fcos_image]

  node_name   = local.template_node
  name        = "fcos-test"
  description = "Throwaway Fedora CoreOS VM for the CephFS aes256k mount test"
  tags        = ["fcos", "test"]

  import_from  = local.fcos_image_id
  datastore_id = local.shared_datastore
  boot_disk = {
    size = 20
  }

  cpu_cores       = 2
  memory          = 2048
  memory_floating = null

  # Ignition goes in as cloud-init vendor data. The cloud-init user isn't used: Butane adds the SSH keys to `core`.
  vendor_data_file_id = proxmox_virtual_environment_file.fcos_test_ignition[0].id
  user_account        = { keys = local.user_account.keys }

  network_devices = [{ bridge = local.cluster_bridge }]
}
