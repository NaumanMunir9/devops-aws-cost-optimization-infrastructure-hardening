# ================================================================
# Module: cloudfront-logging
# Provisions:
#   - S3 bucket for CloudFront access logs
#   - Bucket versioning (disabled — logs don't need versioning)
#   - S3 lifecycle policy for log retention (configurable)
#   - Bucket policy granting CloudFront delivery service write access
# ================================================================

# ── Log Bucket ────────────────────────────────────────────────
resource "aws_s3_bucket" "cloudfront_logs" {
  bucket        = var.cloudfront_log_bucket_name
  force_destroy = false # Protect logs from accidental deletion via terraform destroy

  tags = {
    Name    = var.cloudfront_log_bucket_name
    Purpose = "cloudfront-access-logs"
  }
}

# Block all public access — logs must never be public
resource "aws_s3_bucket_public_access_block" "cloudfront_logs" {
  bucket = aws_s3_bucket.cloudfront_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Server-side encryption for log objects
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudfront_logs" {
  bucket = aws_s3_bucket.cloudfront_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Lifecycle policy — expire logs after configured retention period
resource "aws_s3_bucket_lifecycle_configuration" "cloudfront_logs" {
  bucket = aws_s3_bucket.cloudfront_logs.id

  rule {
    id     = "expire-cloudfront-logs"
    status = "Enabled"

    expiration {
      days = var.cloudfront_log_retention_days
    }

    # Clean up incomplete multipart uploads after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# Grant CloudFront logging service write access to the bucket
resource "aws_s3_bucket_policy" "cloudfront_logs" {
  bucket = aws_s3_bucket.cloudfront_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontLoggingDelivery"
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.cloudfront_logs.arn}/AWSLogs/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl" = "bucket-owner-full-control"
          }
        }
      }
    ]
  })
}
