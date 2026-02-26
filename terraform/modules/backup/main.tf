# ================================================================
# Module: backup
# Provisions AWS Backup for RDS (TimescaleDB) with:
#   - Backup vault (encrypted)
#   - Daily backup plan
#   - Configurable retention
#   - IAM role for AWS Backup service
# ================================================================

# ── IAM Role for AWS Backup ────────────────────────────────────
data "aws_iam_policy_document" "backup_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backup" {
  name               = "${var.name_prefix}-backup-role"
  assume_role_policy = data.aws_iam_policy_document.backup_assume_role.json
}

resource "aws_iam_role_policy_attachment" "backup_managed" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "backup_restore" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

# ── Backup Vault ───────────────────────────────────────────────
resource "aws_backup_vault" "rds" {
  name        = "${var.name_prefix}-rds-vault"
  kms_key_arn = null # Uses AWS-managed key; replace with custom KMS key ARN for BYOK

  tags = {
    Name = "${var.name_prefix}-rds-vault"
  }
}

# ── Backup Plan — Daily at 03:00 UTC ──────────────────────────
resource "aws_backup_plan" "rds_daily" {
  name = "${var.name_prefix}-rds-daily"

  rule {
    rule_name         = "daily-rds-backup"
    target_vault_name = aws_backup_vault.rds.name
    schedule          = "cron(0 3 * * ? *)"  # Daily at 03:00 UTC
    start_window      = 60                   # Must start within 60 minutes of scheduled time
    completion_window = 180                  # Must complete within 3 hours

    lifecycle {
      delete_after = var.backup_retention_days
    }
  }

  tags = {
    Name = "${var.name_prefix}-rds-daily-backup-plan"
  }
}

# ── RDS Selection — target the specific RDS instance ──────────
data "aws_db_instance" "target" {
  db_instance_identifier = var.rds_identifier
}

resource "aws_backup_selection" "rds" {
  iam_role_arn = aws_iam_role.backup.arn
  name         = "${var.name_prefix}-rds-selection"
  plan_id      = aws_backup_plan.rds_daily.id

  resources = [
    data.aws_db_instance.target.db_instance_arn,
  ]
}
