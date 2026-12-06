# Account-level guard rails, applied by the account owner only (never by CI):
# budget alerts, the cost-guard identity, and the identity CI uses to provision
# the lab. Kept separate from ../terraform so CI never needs IAM or budget rights.
terraform {
  required_version = ">= 1.10"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 7.0"
    }
  }
  backend "oci" {}
}

provider "oci" {
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  fingerprint      = var.fingerprint
  private_key_path = var.private_key_path
  region           = var.region
}

locals {
  compartment = var.tenancy_ocid
  tags        = { project = "portfolio-lab", managed_by = "terraform" }
}
