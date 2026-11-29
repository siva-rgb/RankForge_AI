variable "env" {
  type        = string
  description = "Environment name: staging, prod or ephemeral."
  validation {
    condition     = contains(["staging", "prod", "ephemeral"], var.env)
    error_message = "The env value must be staging, prod or ephemeral."
  }
}

variable "region" { type = string }

variable "zone" { type = string }

variable "machine_type" {
  type    = string
  default = "e2-medium"
}

variable "disk_gb" {
  type    = number
  default = 30
}

variable "spot" {
  type        = bool
  default     = false
  description = "Spot VM: much cheaper, but Google can stop it. Never for prod."
}

variable "subnet_cidr" {
  type    = string
  default = "10.10.0.0/24"
}

variable "k3s_version" {
  type    = string
  default = "v1.35.5+k3s1" # same as local k3d
}
