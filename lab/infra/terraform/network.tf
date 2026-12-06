locals {
  compartment = var.compartment_ocid != "" ? var.compartment_ocid : var.tenancy_ocid
  tags        = { project = "portfolio-lab", managed_by = "terraform" }
}

resource "oci_core_vcn" "lab" {
  compartment_id = local.compartment
  display_name   = "lab-vcn"
  cidr_blocks    = ["10.0.0.0/16"]
  dns_label      = "lab"
  freeform_tags  = local.tags
}

resource "oci_core_internet_gateway" "lab" {
  compartment_id = local.compartment
  vcn_id         = oci_core_vcn.lab.id
  display_name   = "lab-igw"
  freeform_tags  = local.tags
}

resource "oci_core_route_table" "public" {
  compartment_id = local.compartment
  vcn_id         = oci_core_vcn.lab.id
  display_name   = "lab-public-rt"
  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.lab.id
  }
  freeform_tags = local.tags
}

# Inbound: SSH from the admin address only. No HTTP/HTTPS: public traffic
# arrives through the outbound Cloudflare Tunnel, so ports 80/443 stay closed.
resource "oci_core_security_list" "lab" {
  compartment_id = local.compartment
  vcn_id         = oci_core_vcn.lab.id
  display_name   = "lab-sl"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  ingress_security_rules {
    source   = var.admin_cidr
    protocol = "6" # TCP
    tcp_options {
      min = 22
      max = 22
    }
  }

  # Node-to-node traffic inside the VCN only (k3s API, kubelet, flannel VXLAN).
  ingress_security_rules {
    source   = "10.0.0.0/16"
    protocol = "all"
  }

  # Path MTU discovery.
  ingress_security_rules {
    source   = "0.0.0.0/0"
    protocol = "1" # ICMP
    icmp_options {
      type = 3
      code = 4
    }
  }
  freeform_tags = local.tags
}

resource "oci_core_subnet" "public" {
  compartment_id    = local.compartment
  vcn_id            = oci_core_vcn.lab.id
  display_name      = "lab-public"
  cidr_block        = "10.0.1.0/24"
  dns_label         = "public"
  route_table_id    = oci_core_route_table.public.id
  security_list_ids = [oci_core_security_list.lab.id]
  freeform_tags     = local.tags
}
