variable "tenancy_ocid" { type = string }
variable "user_ocid" { type = string }
variable "fingerprint" { type = string }
variable "private_key_path" { type = string }

variable "region" {
  type    = string
  default = "ca-montreal-1"
}

variable "compartment_ocid" {
  description = "Compartment for all resources. Defaults to the tenancy root."
  type        = string
  default     = ""
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/portfolio_lab.pub"
}

variable "admin_cidr" {
  description = "Only this address range may reach SSH (your home IP, e.g. 203.0.113.7/32)."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "admin_cidr must be a real CIDR and not the whole internet."
  }
}

variable "arm_enabled" {
  description = "Create the optional 4 OCPU / 24 GB ARM node (needs Oracle capacity)."
  type        = bool
  default     = false
}

variable "instance_ocpus" {
  description = "Always Free allows 4 Ampere OCPUs and 24 GB in total."
  type        = number
  default     = 4
}

variable "instance_memory_gb" {
  type    = number
  default = 24
}

variable "budget_alert_email" { type = string }

variable "cloudflare_account_id" { type = string }

variable "domain" {
  type    = string
  default = "manthanprajapati.com"
}

variable "github_pages_host" {
  type    = string
  default = "manthan179.github.io"
}
