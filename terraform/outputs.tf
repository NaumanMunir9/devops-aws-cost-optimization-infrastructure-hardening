output "sns_topic_arn" {
  description = "ARN of the SNS topic for CloudWatch alarm notifications"
  value       = module.cloudwatch_alarms.sns_topic_arn
}

output "cloudwatch_alarm_arns" {
  description = "ARNs of all CloudWatch alarms created"
  value       = module.cloudwatch_alarms.alarm_arns
}

output "cloudfront_log_bucket_name" {
  description = "S3 bucket receiving CloudFront access logs"
  value       = module.cloudfront_logging.log_bucket_name
}

output "cloudfront_log_bucket_arn" {
  description = "ARN of the CloudFront log bucket"
  value       = module.cloudfront_logging.log_bucket_arn
}

output "app_security_group_id" {
  description = "ID of the application security group (CloudFront-restricted inbound)"
  value       = module.security_groups.app_security_group_id
}

output "db_security_group_id" {
  description = "ID of the RDS security group (app SG-only inbound on 5432)"
  value       = module.security_groups.db_security_group_id
}

output "bastion_security_group_id" {
  description = "ID of the bastion/SSH gateway security group"
  value       = module.security_groups.bastion_security_group_id
}

output "backup_vault_arn" {
  description = "ARN of the AWS Backup vault for RDS"
  value       = module.backup.backup_vault_arn
}

output "backup_plan_id" {
  description = "ID of the AWS Backup plan"
  value       = module.backup.backup_plan_id
}
