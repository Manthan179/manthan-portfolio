# Least-privilege identity for the cost guard (.github/workflows/cost-guard.yml).
# It can read cost data and power servers on or off, nothing else: it cannot
# create, change or delete resources. Its private key exists only on the
# operator's machine and in GitHub's encrypted secrets.

variable "costguard_public_key_path" {
  type    = string
  default = "~/.oci/costguard_public.pem"
}

resource "oci_identity_user" "costguard" {
  compartment_id = var.tenancy_ocid
  name           = "cost-guard"
  description    = "Stops servers when monthly spend reaches $5 (GitHub Actions)"
  email          = var.budget_alert_email
  freeform_tags  = local.tags
}

resource "oci_identity_group" "costguard" {
  compartment_id = var.tenancy_ocid
  name           = "cost-guard"
  description    = "Read cost, stop servers"
  freeform_tags  = local.tags
}

resource "oci_identity_user_group_membership" "costguard" {
  user_id  = oci_identity_user.costguard.id
  group_id = oci_identity_group.costguard.id
}

resource "oci_identity_policy" "costguard" {
  compartment_id = var.tenancy_ocid
  name           = "cost-guard"
  description    = "Cost guard: read usage, power instances"
  statements = [
    "Allow group cost-guard to read usage-reports in tenancy",
    "Allow group cost-guard to use instances in tenancy",
    "Allow group cost-guard to inspect compartments in tenancy",
  ]
  freeform_tags = local.tags
}

resource "oci_identity_api_key" "costguard" {
  user_id   = oci_identity_user.costguard.id
  key_value = file(pathexpand(var.costguard_public_key_path))
}

output "costguard_user_ocid" {
  value = oci_identity_user.costguard.id
}

output "costguard_fingerprint" {
  value = oci_identity_api_key.costguard.fingerprint
}
