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

variable "micro_count" {
  description = "Number of Always Free AMD micro VMs (0-2)."
  type        = number
  default     = 0
}

variable "arm_enabled" {
  description = "Create the optional 2 OCPU / 12 GB ARM node (needs Oracle capacity)."
  type        = bool
  default     = false
}

# Oracle's Always Free A1 allowance is now 1,500 OCPU-hours and 9,000 GB-hours a
# month, i.e. 2 OCPUs and 12 GB (it was 4 / 24 before mid-2026). Anything bigger is billed.
variable "instance_ocpus" {
  description = "Ampere OCPUs for the ARM node. Always Free covers 2."
  type        = number
  default     = 2
  validation {
    condition     = var.instance_ocpus <= 2
    error_message = "More than 2 Ampere OCPUs is outside Oracle's Always Free allowance."
  }
}

variable "instance_memory_gb" {
  description = "Memory for the ARM node. Always Free covers 12 GB."
  type        = number
  default     = 12
  validation {
    condition     = var.instance_memory_gb <= 12
    error_message = "More than 12 GB is outside Oracle's Always Free allowance."
  }
}


variable "cloudflare_account_id" { type = string }

variable "domain" {
  type    = string
  default = "manthanprajapati.com"
}

variable "github_pages_host" {
  type    = string
  default = "manthan179.github.io"
}

# Grafana Cloud (monitoring backend). Tokens are sensitive: set via TF_VAR_* only.
variable "gc_prom_url" { type = string }
variable "gc_prom_user" { type = string }
variable "gc_loki_url" { type = string }
variable "gc_loki_user" { type = string }
variable "gc_write_token" {
  type      = string
  sensitive = true
}
variable "gc_read_token" {
  type      = string
  sensitive = true
}
