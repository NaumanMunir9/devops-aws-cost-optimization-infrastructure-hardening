output "log_bucket_name" {
  description = "Name of the CloudFront log S3 bucket"
  value       = aws_s3_bucket.cloudfront_logs.bucket
}

output "log_bucket_arn" {
  description = "ARN of the CloudFront log S3 bucket"
  value       = aws_s3_bucket.cloudfront_logs.arn
}

output "log_bucket_domain_name" {
  description = "S3 bucket domain name — use as CloudFront logging target"
  value       = aws_s3_bucket.cloudfront_logs.bucket_domain_name
}
