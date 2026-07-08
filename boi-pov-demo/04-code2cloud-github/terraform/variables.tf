variable "region" {
  description = "AWS region for the demo resources"
  type        = string
  default     = "eu-west-1"
}

variable "name_prefix" {
  description = "Prefix for demo resource names"
  type        = string
  default     = "sysdig-pov"
}

# Flip this to demonstrate the fix. When true, the security group allows the whole
# internet (0.0.0.0/0) on SSH -> Sysdig IaC scan FAILS ("no public ingress").
# Set false (and provide allowed_cidr) to pass.
variable "allow_public_ingress" {
  description = "Insecure toggle: open SSH to the world"
  type        = bool
  default     = true
}

variable "allowed_cidr" {
  description = "CIDR allowed when allow_public_ingress = false"
  type        = string
  default     = "10.0.0.0/8"
}
