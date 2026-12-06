# Guard rail: email me if anything in this tenancy ever costs money.
resource "oci_budget_budget" "guard" {
  compartment_id = var.tenancy_ocid
  display_name   = "portfolio-lab-guard"
  amount         = 1
  reset_period   = "MONTHLY"
  target_type    = "COMPARTMENT"
  targets        = [local.compartment]
}

resource "oci_budget_alert_rule" "any_spend" {
  budget_id      = oci_budget_budget.guard.id
  display_name   = "any-actual-spend"
  type           = "ACTUAL"
  threshold      = 1
  threshold_type = "PERCENTAGE"
  recipients     = var.budget_alert_email
  message        = "The portfolio lab tenancy has started spending money. Check what changed."
}
