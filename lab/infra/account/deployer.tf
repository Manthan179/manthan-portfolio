# Identity for GitHub Actions to provision the lab (../terraform): network,
# instances and the state bucket only. No IAM, budget or billing rights.
variable "deployer_public_key_path" {
  type    = string
  default = "~/.oci/deployer_public.pem"
}

resource "oci_identity_user" "deployer" {
  compartment_id = var.tenancy_ocid
  name           = "lab-deployer"
  description    = "GitHub Actions: provisions the portfolio lab (network, instances)"
  email          = var.budget_alert_email
  freeform_tags  = local.tags
}

resource "oci_identity_group" "deployer" {
  compartment_id = var.tenancy_ocid
  name           = "lab-deployer"
  description    = "Provision lab network and instances"
  freeform_tags  = local.tags
}

resource "oci_identity_user_group_membership" "deployer" {
  user_id  = oci_identity_user.deployer.id
  group_id = oci_identity_group.deployer.id
}

resource "oci_identity_policy" "deployer" {
  compartment_id = var.tenancy_ocid
  name           = "lab-deployer"
  description    = "Lab provisioning only"
  statements = [
    "Allow group lab-deployer to manage instance-family in tenancy",
    "Allow group lab-deployer to manage virtual-network-family in tenancy",
    "Allow group lab-deployer to use volume-family in tenancy",
    "Allow group lab-deployer to read app-catalog-listing in tenancy",
    "Allow group lab-deployer to inspect compartments in tenancy",
    "Allow group lab-deployer to read buckets in tenancy where target.bucket.name='tf-state-portfolio'",
    "Allow group lab-deployer to manage objects in tenancy where target.bucket.name='tf-state-portfolio'",
  ]
  freeform_tags = local.tags
}

resource "oci_identity_api_key" "deployer" {
  user_id   = oci_identity_user.deployer.id
  key_value = file(pathexpand(var.deployer_public_key_path))
}

output "deployer_user_ocid" {
  value = oci_identity_user.deployer.id
}

output "deployer_fingerprint" {
  value = oci_identity_api_key.deployer.fingerprint
}
