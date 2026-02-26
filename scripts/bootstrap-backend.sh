#!/bin/bash
# ============================================================
# bootstrap-backend.sh — One-time setup of Terraform remote state
# Creates S3 bucket + DynamoDB lock table for Terraform backend.
# Run once per environment before the first terraform init.
#
# Usage: bash scripts/bootstrap-backend.sh [--region eu-west-1]
# Requirements: aws CLI v2
# ============================================================
set -euo pipefail

REGION="${AWS_DEFAULT_REGION:-eu-west-1}"
BUCKET_NAME="${TF_STATE_BUCKET:-}"
TABLE_NAME="terraform-state-lock"

while [[ $# -gt 0 ]]; do
  case $1 in
    --region) REGION="$2"; shift 2 ;;
    --bucket) BUCKET_NAME="$2"; shift 2 ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
done

if [[ -z "$BUCKET_NAME" ]]; then
  echo "ERROR: S3 bucket name required"
  echo "  Set TF_STATE_BUCKET env var, or pass --bucket <name>"
  exit 1
fi

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo "▶ Bootstrapping Terraform backend"
echo "  Account:    ${ACCOUNT_ID}"
echo "  Region:     ${REGION}"
echo "  S3 Bucket:  ${BUCKET_NAME}"
echo "  DynamoDB:   ${TABLE_NAME}"
echo ""

# S3 bucket
echo "▶ Creating S3 bucket: ${BUCKET_NAME}"
if [[ "$REGION" == "us-east-1" ]]; then
  aws s3api create-bucket --bucket "$BUCKET_NAME" --region "$REGION" --output none
else
  aws s3api create-bucket \
    --bucket "$BUCKET_NAME" \
    --region "$REGION" \
    --create-bucket-configuration LocationConstraint="$REGION" \
    --output none
fi

aws s3api put-bucket-versioning \
  --bucket "$BUCKET_NAME" \
  --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption \
  --bucket "$BUCKET_NAME" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block \
  --bucket "$BUCKET_NAME" \
  --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
echo "✅ S3 bucket ready"

# DynamoDB lock table
echo "▶ Creating DynamoDB lock table: ${TABLE_NAME}"
aws dynamodb create-table \
  --table-name "$TABLE_NAME" \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region "$REGION" \
  --output none 2>/dev/null || echo "  (Table already exists — skipping)"
echo "✅ DynamoDB lock table ready"

echo ""
echo "════════════════════════════════════════════════════"
echo "  Terraform backend bootstrapped."
echo "  Run: cd terraform && terraform init"
echo "════════════════════════════════════════════════════"
