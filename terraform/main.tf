# ============================================================
# Root module — AWS Cost Optimization & Infrastructure Hardening
# ============================================================
# Calls four child modules:
#   1. cloudwatch-alarms  — EC2, RDS, CloudFront alarms + SNS
#   2. security-groups    — Least-privilege SG rules
#   3. cloudfront-logging — S3 access log bucket + lifecycle
#   4. backup             — AWS Backup for RDS
# ============================================================

locals {
  name_prefix = "aws-cost-opt-${var.environment}"
}

# ── Module 1: CloudWatch Alarms ──────────────────────────────
module "cloudwatch_alarms" {
  source = "./modules/cloudwatch-alarms"

  environment            = var.environment
  name_prefix            = local.name_prefix
  aws_region             = var.aws_region
  alarm_email            = var.alarm_email
  ec2_instance_ids       = var.ec2_instance_ids
  rds_identifier         = var.rds_identifier
  cloudfront_distribution_id = var.cloudfront_distribution_id
  log_retention_days     = var.log_retention_days
}

# ── Module 2: Security Groups ────────────────────────────────
module "security_groups" {
  source = "./modules/security-groups"

  environment               = var.environment
  name_prefix               = local.name_prefix
  vpc_id                    = var.vpc_id
  allowed_ssh_cidrs         = var.allowed_ssh_cidrs
  app_security_group_ids    = var.app_security_group_ids
  bastion_security_group_id = var.bastion_security_group_id
}

# ── Module 3: CloudFront Access Logging ─────────────────────
module "cloudfront_logging" {
  source = "./modules/cloudfront-logging"

  environment                    = var.environment
  name_prefix                    = local.name_prefix
  cloudfront_log_bucket_name     = var.cloudfront_log_bucket_name
  cloudfront_domain_name         = var.cloudfront_domain_name
  cloudfront_distribution_id     = var.cloudfront_distribution_id
  cloudfront_log_retention_days  = var.cloudfront_log_retention_days
}

# ── Module 4: RDS Backup ─────────────────────────────────────
module "backup" {
  source = "./modules/backup"

  environment          = var.environment
  name_prefix          = local.name_prefix
  aws_region           = var.aws_region
  rds_identifier       = var.rds_identifier
  backup_retention_days = var.backup_retention_days
}
