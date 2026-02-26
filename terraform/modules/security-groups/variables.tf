variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "name_prefix" {
  description = "Prefix for resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for security group creation"
  type        = string
}

variable "allowed_ssh_cidrs" {
  description = "CIDR blocks permitted for SSH access to bastion"
  type        = list(string)
}

variable "app_security_group_ids" {
  description = "SG IDs of app servers — allowed to reach RDS on 5432"
  type        = list(string)
  default     = []
}

variable "bastion_security_group_id" {
  description = "Existing bastion SG ID (empty = create new)"
  type        = string
  default     = ""
}
