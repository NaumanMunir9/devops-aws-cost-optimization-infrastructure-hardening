variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "eu-west-1"
}

variable "environment" {
  description = "Deployment environment: production or staging"
  type        = string

  validation {
    condition     = contains(["production", "staging"], var.environment)
    error_message = "environment must be 'production' or 'staging'."
  }
}

variable "vpc_id" {
  description = "VPC ID where resources live"
  type        = string
}

variable "rds_identifier" {
  description = "RDS instance identifier (TimescaleDB)"
  type        = string
}

variable "rds_instance_class" {
  description = "RDS instance class — for staging use db.t3.medium to reduce cost"
  type        = string
  default     = "db.t3.medium"
}

variable "cloudfront_distribution_id" {
  description = "CloudFront distribution ID for access logging and alarms"
  type        = string
}

variable "cloudfront_log_bucket_name" {
  description = "S3 bucket name for CloudFront access logs (must be globally unique)"
  type        = string
}

variable "cloudfront_domain_name" {
  description = "CloudFront distribution domain name (for log bucket policy)"
  type        = string
}

variable "route53_hosted_zone_id" {
  description = "Route53 hosted zone ID for DNSSEC enablement"
  type        = string
}

variable "alarm_email" {
  description = "Email address for CloudWatch alarm SNS notifications"
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch log group retention in days"
  type        = number
  default     = 90

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a valid CloudWatch retention value."
  }
}

variable "cloudfront_log_retention_days" {
  description = "S3 lifecycle rule expiration for CloudFront access logs"
  type        = number
  default     = 90
}

variable "backup_retention_days" {
  description = "AWS Backup retention period for RDS snapshots"
  type        = number
  default     = 7
}

variable "ec2_instance_ids" {
  description = "List of EC2 instance IDs to monitor with CloudWatch alarms"
  type        = list(string)
  default     = []
}

variable "allowed_ssh_cidrs" {
  description = "CIDR blocks allowed to reach the SSH bastion (port 22)"
  type        = list(string)
}

variable "app_security_group_ids" {
  description = "Security group IDs of application servers (for DB SG ingress rule)"
  type        = list(string)
  default     = []
}

variable "bastion_security_group_id" {
  description = "Existing bastion security group ID to update (leave empty to create new)"
  type        = string
  default     = ""
}
