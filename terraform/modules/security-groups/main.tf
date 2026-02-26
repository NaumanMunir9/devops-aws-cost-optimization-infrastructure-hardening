# ================================================================
# Module: security-groups
# Implements least-privilege security group rules for:
#   - App servers (HTTPS from CloudFront managed prefix list only)
#   - RDS (5432 from app SG only — no public access)
#   - Bastion/SSH gateway (22 from known CIDRs only)
# ================================================================

# ── Fetch CloudFront managed prefix list ──────────────────────
# CloudFront publishes its edge IP ranges as an AWS-managed prefix list.
# Using this instead of 0.0.0.0/0 ensures only CloudFront IPs reach the app.
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

# ── Application Security Group ────────────────────────────────
resource "aws_security_group" "app" {
  name        = "${var.name_prefix}-app-sg"
  description = "App servers: HTTPS from CloudFront only, outbound unrestricted"
  vpc_id      = var.vpc_id

  # Allow HTTPS from CloudFront edge IPs only
  ingress {
    description     = "HTTPS from CloudFront origin-facing IPs"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    prefix_list_ids = [data.aws_ec2_managed_prefix_list.cloudfront.id]
  }

  # Allow HTTP from CloudFront (redirect handled at app level)
  ingress {
    description     = "HTTP from CloudFront origin-facing IPs"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    prefix_list_ids = [data.aws_ec2_managed_prefix_list.cloudfront.id]
  }

  # Allow SSH from bastion only (if bastion SG provided)
  dynamic "ingress" {
    for_each = var.bastion_security_group_id != "" ? [var.bastion_security_group_id] : []
    content {
      description     = "SSH from bastion"
      from_port       = 22
      to_port         = 22
      protocol        = "tcp"
      security_groups = [ingress.value]
    }
  }

  # Unrestricted outbound — app needs to call external APIs, DB, etc.
  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name_prefix}-app-sg"
    Tier = "application"
  }
}

# ── Database Security Group ────────────────────────────────────
resource "aws_security_group" "db" {
  name        = "${var.name_prefix}-db-sg"
  description = "RDS TimescaleDB: PostgreSQL from app SG only"
  vpc_id      = var.vpc_id

  # Allow PostgreSQL/TimescaleDB from app servers only
  dynamic "ingress" {
    for_each = var.app_security_group_ids
    content {
      description     = "PostgreSQL from app server SG"
      from_port       = 5432
      to_port         = 5432
      protocol        = "tcp"
      security_groups = [ingress.value]
    }
  }

  # RDS outbound not needed — restrict to nothing
  egress {
    description = "Deny all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["127.0.0.1/32"] # effectively deny all
  }

  tags = {
    Name = "${var.name_prefix}-db-sg"
    Tier = "database"
  }
}

# ── Bastion / SSH Gateway Security Group ─────────────────────
resource "aws_security_group" "bastion" {
  # Only create if no existing SG was provided
  count = var.bastion_security_group_id == "" ? 1 : 0

  name        = "${var.name_prefix}-bastion-sg"
  description = "SSH bastion: port 22 from known CIDRs only"
  vpc_id      = var.vpc_id

  ingress {
    description = "SSH from trusted CIDRs (office, VPN)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidrs
  }

  egress {
    description = "All outbound (bastion needs to reach internal resources)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name_prefix}-bastion-sg"
    Tier = "bastion"
  }
}
