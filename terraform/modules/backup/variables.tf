variable "environment" {
  type = string
}

variable "name_prefix" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "rds_identifier" {
  description = "RDS instance identifier to protect with AWS Backup"
  type        = string
}

variable "backup_retention_days" {
  description = "Number of days to retain RDS backup recovery points"
  type        = number
  default     = 7
}
