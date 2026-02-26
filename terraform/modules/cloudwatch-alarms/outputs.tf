output "sns_topic_arn" {
  description = "ARN of the SNS alarm topic"
  value       = aws_sns_topic.alarms.arn
}

output "alarm_arns" {
  description = "Map of all CloudWatch alarm ARNs"
  value = merge(
    { for k, v in aws_cloudwatch_metric_alarm.ec2_cpu_high : "ec2_cpu_${k}" => v.arn },
    { for k, v in aws_cloudwatch_metric_alarm.ec2_status_check_failed : "ec2_status_${k}" => v.arn },
    {
      rds_cpu         = aws_cloudwatch_metric_alarm.rds_cpu_high.arn
      rds_connections = aws_cloudwatch_metric_alarm.rds_connections_high.arn
      rds_storage     = aws_cloudwatch_metric_alarm.rds_storage_low.arn
      rds_latency     = aws_cloudwatch_metric_alarm.rds_read_latency_high.arn
      cf_5xx          = aws_cloudwatch_metric_alarm.cloudfront_5xx_rate.arn
      cf_4xx          = aws_cloudwatch_metric_alarm.cloudfront_4xx_rate.arn
    }
  )
}

output "log_group_application_arn" {
  description = "ARN of the application CloudWatch Log Group"
  value       = aws_cloudwatch_log_group.application.arn
}

output "log_group_system_arn" {
  description = "ARN of the system CloudWatch Log Group"
  value       = aws_cloudwatch_log_group.system.arn
}
