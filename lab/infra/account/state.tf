# Remote state for both Terraform roots (free tier: 20 GB Object Storage).
data "oci_objectstorage_namespace" "ns" {
  compartment_id = var.tenancy_ocid
}

resource "oci_objectstorage_bucket" "tfstate" {
  compartment_id = local.compartment
  namespace      = data.oci_objectstorage_namespace.ns.namespace
  name           = "tf-state-portfolio"
  access_type    = "NoPublicAccess"
  versioning     = "Enabled" # recover from a bad state write
  freeform_tags  = local.tags
}

output "state_namespace" {
  value = data.oci_objectstorage_namespace.ns.namespace
}
