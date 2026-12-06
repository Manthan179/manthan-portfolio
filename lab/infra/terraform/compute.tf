data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# Two Always Free AMD micro VMs (1 OCPU burstable, 1 GB RAM each): k3s server + agent.
# Chosen because Always Free ARM capacity in ca-montreal-1 was exhausted when the
# lab was built (see docs/adr/0005). The ARM node below can be switched on later.
data "oci_core_images" "ubuntu_amd" {
  compartment_id           = local.compartment
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.E2.1.Micro"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

resource "oci_core_instance" "node" {
  count               = 2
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

# Optional Always Free ARM node (4 OCPU / 24 GB), off by default: Oracle had no
# capacity for it in ca-montreal-1. Enable with arm_enabled = true when it does.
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
    boot_volume_size_in_gbs = 100
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    hostname_label   = "k3sarm"
  }

  metadata = {
    ssh_authorized_keys = file(pathexpand(var.ssh_public_key_path))
  }

  lifecycle {
    ignore_changes = [source_details[0].source_id]
  }

  freeform_tags = local.tags
}
