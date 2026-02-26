variable "environment" {
  type = string
}

variable "name_prefix" {
  type = string
}

variable "cloudfront_log_bucket_name" {
  description = "S3 bucket name for CloudFront access logs (globally unique)"
  type        = string
}

variable "cloudfront_domain_name" {
  description = "CloudFront distribution domain name (e.g., dXXXX.cloudfront.net)"
  type        = string
}

variable "cloudfront_distribution_id" {
  description = "CloudFront distribution ID"
  type        = string
}

variable "cloudfront_log_retention_days" {
  description = "Days before CloudFront log objects are expired from S3"
  type        = number
  default     = 90
}
