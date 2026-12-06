data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# Always Free AMD micro VMs (1 GB RAM, 1/8 OCPU burstable). Tried as a fallback when
# ARM capacity was exhausted; k3s's control plane alone (~425 MB) left them swapping,
# so they're off by default (docs/adr/0005). Kept for small non-Kubernetes uses.
data "oci_core_images" "ubuntu_amd" {
  compartment_id           = local.compartment
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.E2.1.Micro"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

resource "oci_core_instance" "node" {
  count               = var.micro_count
  compartment_id      = local.compartment
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "k3s-micro-${count.index}"
  shape               = "VM.Standard.E2.1.Micro"

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_amd.images[0].id
    boot_volume_size_in_gbs = 50 # 2 x 50 GB, within the 200 GB Always Free allowance
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    hostname_label   = "k3s${count.index}"
  }

  metadata = {
    ssh_authorized_keys = file(pathexpand(var.ssh_public_key_path))
  }

  # A new image release must not silently rebuild the servers.
  lifecycle {
    ignore_changes = [source_details[0].source_id]
  }

  freeform_tags = local.tags
}

moved {
  from = oci_core_instance.micro
  to   = oci_core_instance.node
}

# Always Free ARM node (2 OCPU / 12 GB), enabled by the provision workflow: Oracle
# had no capacity for it in ca-montreal-1 at build time.
data "oci_core_images" "ubuntu_arm" {
  compartment_id           = local.compartment
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.A1.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

resource "oci_core_instance" "k3s" {
  count               = var.arm_enabled ? 1 : 0
  compartment_id      = local.compartment
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "k3s-arm"
  shape               = "VM.Standard.A1.Flex"

  shape_config {
    ocpus         = var.instance_ocpus
    memory_in_gbs = var.instance_memory_gb
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_arm.images[0].id
    boot_volume_size_in_gbs = 100 # within the 200 GB Always Free block storage
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    hostname_label   = "k3sarm"
  }

  # The server configures itself on first boot (cloud-init + ansible-pull), so no
  # one needs to SSH in. Secrets ride in user_data, readable only by the account
  # owner and by root on the VM (docs/adr/0006).
  metadata = {
    ssh_authorized_keys = file(pathexpand(var.ssh_public_key_path))
    user_data = base64encode(templatefile("${path.module}/cloud-init.yaml.tftpl", {
      repo_url          = "https://github.com/Manthan179/manthan-portfolio.git"
      cloudflared_token = data.cloudflare_zero_trust_tunnel_cloudflared_token.lab.token
      gc_prom_url       = var.gc_prom_url
      gc_prom_user      = var.gc_prom_user
      gc_loki_url       = var.gc_loki_url
      gc_loki_user      = var.gc_loki_user
      gc_write_token    = var.gc_write_token
      gc_read_token     = var.gc_read_token
    }))
  }

  # Neither a new image nor a rotated secret may silently rebuild the server.
  lifecycle {
    ignore_changes = [source_details[0].source_id, metadata["user_data"]]
  }

  freeform_tags = local.tags
}
