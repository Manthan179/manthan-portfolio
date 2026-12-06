# Cost guard rails. Oracle budgets can only email, so the hard stop lives in
# costguard.tf (a scheduled GitHub Actions job that stops servers at $5).
resource "oci_budget_budget" "guard" {
  compartment_id = var.tenancy_ocid
  display_name   = "portfolio-lab-guard"
  amount         = 10
  reset_period   = "MONTHLY"
  target_type    = "COMPARTMENT"
  targets        = [local.compartment]
}

locals {
  budget_alerts = {
    "actual-1-usd"    = { type = "ACTUAL", pct = 10, msg = "The portfolio lab has spent $1 this month. Everything should be free tier: check what changed." }
    "actual-5-usd"    = { type = "ACTUAL", pct = 50, msg = "The portfolio lab reached $5 this month. The cost guard stops all servers at this point." }
    "forecast-10-usd" = { type = "FORECAST", pct = 100, msg = "The portfolio lab is forecast to reach $10 this month." }
  }
}

resource "oci_budget_alert_rule" "alerts" {
  for_each       = local.budget_alerts
  budget_id      = oci_budget_budget.guard.id
  display_name   = each.key
  type           = each.value.type
  threshold      = each.value.pct
  threshold_type = "PERCENTAGE"
  recipients     = var.budget_alert_email
  message        = each.value.msg
}
