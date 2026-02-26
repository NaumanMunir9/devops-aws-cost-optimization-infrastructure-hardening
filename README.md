# AWS Cost Optimization & Infrastructure Hardening

> Structured AWS cost reduction, security hardening, and observability for production environments running EC2, RDS, CloudFront, and VPC networking.

## Problem Statement

Production AWS environments often grow organically — EC2 instances are over-provisioned, Reserved Instance strategies are based on guesswork rather than usage data, and security groups accumulate permissive rules over time. The result: 20–40% of monthly AWS spend is waste, and the attack surface expands silently. Without structured rightsizing, Savings Plan analysis, and centralized monitoring, teams discover these problems only when the bill arrives or an incident occurs.

## Solution Overview

This repository provides a complete infrastructure-as-code and scripting toolkit to: (1) analyze actual AWS usage and generate a data-driven Savings Plan recommendation, (2) harden security groups, enable DNSSEC, and configure CloudFront access logging, and (3) deploy CloudWatch alarms and centralized log retention for ongoing observability. Every component is Terraform-managed for repeatability across staging and production.

## Architecture

```mermaid
flowchart TB
    subgraph Cost["💰 Cost Optimization Layer"]
        CE[AWS Cost Explorer\nUsage Analysis]
        SP[Compute Savings Plans\n1-Year Partial Upfront]
        RI[Reserved Instances\nRDS + steady EC2]
        RS[Rightsizing\nEC2 Instance Scheduler]
    end

    subgraph Compute["⚙️ Compute & Database"]
        EC2[EC2 Fleet\nProduction + Staging]
        RDS[RDS TimescaleDB\nProduction]
        RDS_STG[RDS TimescaleDB\nStaging — scaled down]
        CFF[CloudFront\nCDN + Edge]
    end

    subgraph Security["🔒 Security Hardening"]
        SG[Security Groups\nLeast-privilege rules]
        DNSSEC[DNSSEC\nRoute53 staging + prod]
        SSH[SSH Gateway\nBastion hardening]
        WAF[CloudFront\nFirewall rules]
    end

    subgraph Observability["📊 Observability"]
        CW[CloudWatch Alarms\nCPU · Memory · DB Load]
        CWLG[CloudWatch Log Groups\nRetention policies]
        CWLOGS[CloudFront Access Logs\nS3 + retention]
        BACKUP[AWS Backup\nRDS automated backups]
    end

    subgraph CICD["⚙️ CI/CD"]
        GHA[GitHub Actions\nTerraform plan + apply]
    end

    CE --> SP
    CE --> RI
    CE --> RS
    SP --> EC2
    RI --> RDS
    RS --> EC2

    EC2 --> SG
    RDS --> BACKUP
    CFF --> WAF
    CFF --> CWLOGS

    SG --> SSH
    DNSSEC --> CFF

    EC2 --> CW
    RDS --> CW
    CW --> CWLG

    GHA --> Compute
    GHA --> Security
    GHA --> Observability
```

## Tech Stack

| Layer | Technology |
|---|---|
| Cloud | AWS |
| IaC | Terraform ~> 1.7 |
| Compute | Amazon EC2 |
| Database | Amazon RDS (TimescaleDB / PostgreSQL) |
| CDN | Amazon CloudFront |
| DNS | Amazon Route53 + DNSSEC |
| Monitoring | Amazon CloudWatch (Alarms + Log Groups) |
| Backup | AWS Backup |
| Cost Analysis | AWS Cost Explorer + Compute Optimizer |
| CI/CD | GitHub Actions |
| Networking | AWS VPC + Security Groups |

## Prerequisites

- [ ] AWS CLI v2 installed (`brew install awscli` / `apt install awscli`)
- [ ] Terraform >= 1.7 installed (`brew install terraform`)
- [ ] AWS credentials configured with AdministratorAccess or scoped policy (see `scripts/iam-policy.json`)
- [ ] S3 bucket + DynamoDB table for Terraform remote state (created by `scripts/bootstrap-backend.sh`)
- [ ] `jq` installed for cost analysis scripts (`brew install jq`)

## Quick Start

```bash
# 1. Clone and enter repo
git clone https://github.com/NaumanMunir9/devops-aws-cost-optimization-infrastructure-hardening
cd devops-aws-cost-optimization-infrastructure-hardening

# 2. Bootstrap Terraform backend (do this once)
bash scripts/bootstrap-backend.sh

# 3. Run cost analysis and get Savings Plan recommendation
bash scripts/savings-plan-analyzer.sh

# 4. Review rightsizing opportunities
bash scripts/rightsizing-report.sh

# 5. Deploy CloudWatch alarms, security hardening, CloudFront logging
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your AWS account values
terraform init
terraform plan
terraform apply
```

## Detailed Deployment Steps

### Step 1 — Analyze Current Cost Structure

Run the cost analysis script to pull 90-day trailing usage from AWS Cost Explorer. This identifies your stable baseline compute hours (the foundation for safe Savings Plan sizing).

```bash
bash scripts/savings-plan-analyzer.sh --days 90 --output cost-optimization/savings-plan-report.json
```

Output: JSON report with recommended Savings Plan coverage percentage, estimated savings, and payback period.

### Step 2 — Rightsize EC2 Instances

Pull AWS Compute Optimizer recommendations and cross-reference with CloudWatch CPU/memory metrics:

```bash
bash scripts/rightsizing-report.sh --region eu-west-1
```

Output: Markdown table of over-provisioned instances with recommended downsizes and estimated monthly savings.

### Step 3 — Deploy Terraform (Security + Observability + Logging)

```bash
cd terraform
terraform init -backend-config="bucket=<your-tfstate-bucket>"
terraform workspace select production  # or staging
terraform plan -out=tfplan
terraform apply tfplan
```

This deploys:
- CloudWatch alarms (CPU, DB connections, memory, 5xx errors)
- CloudFront access logging to S3 with 90-day retention
- Centralized CloudWatch log group retention policy
- Hardened security group rules (least privilege)
- AWS Backup plan for RDS

### Step 4 — Enable DNSSEC

DNSSEC must be enabled per-hosted-zone. The script handles key signing key (KSK) creation and zone signing:

```bash
bash scripts/dnssec-enable.sh --hosted-zone-id <ZONE_ID> --env staging
# Verify with: dig +dnssec example.com
# Then repeat for production after staging is confirmed
```

### Step 5 — Scale Down Staging RDS (TimescaleDB)

Staging TimescaleDB can be scaled to a smaller instance class during off-hours or permanently:

```bash
cd terraform
terraform apply -target=module.rds_staging -var="staging_rds_instance_class=db.t3.medium"
```

### Step 6 — Configure SSH Gateway Hardening

```bash
bash scripts/update-ssh-gateway.sh --env production
```

Updates SSH bastion AMI to latest Amazon Linux 2023, restricts SSH access to known CIDR ranges, and disables password authentication.

## Configuration Reference

| Variable | Description | Default | Required |
|---|---|---|---|
| `aws_region` | Primary AWS region | `eu-west-1` | Yes |
| `environment` | `production` or `staging` | — | Yes |
| `vpc_id` | Target VPC ID | — | Yes |
| `rds_identifier` | RDS instance identifier | — | Yes |
| `cloudfront_distribution_id` | CloudFront distribution ID | — | Yes |
| `route53_hosted_zone_id` | Route53 hosted zone ID | — | Yes |
| `alarm_sns_topic_arn` | SNS topic ARN for CloudWatch alerts | — | Yes |
| `log_retention_days` | CloudWatch log group retention | `90` | No |
| `cloudfront_log_bucket` | S3 bucket for CloudFront access logs | — | Yes |
| `backup_retention_days` | RDS backup retention period | `7` | No |
| `staging_rds_instance_class` | RDS instance class for staging | `db.t3.medium` | No |

## Architecture Decisions

- **Compute Savings Plans over EC2 Instance Savings Plans:** Compute Savings Plans apply across any instance family/region/OS, providing flexibility when instance types change during rightsizing — avoids the trap of locking into a specific instance type that gets deprecated or rightsized away.
- **90-day trailing usage baseline:** Buying Savings Plans on 30-day history risks overcommitting on seasonal peaks; 90-day smooths out spikes and gives a conservative stable baseline.
- **Terraform modules over monolithic config:** Each concern (CloudWatch alarms, security groups, CloudFront logging, backup) is an independent module — staging and production can be applied independently with `terraform workspace`.
- **CloudWatch over third-party APM:** For a production AWS environment already on EC2 + RDS + CloudFront, CloudWatch is native, zero-overhead, and zero cost at baseline — eliminating the need to add a new vendor for basic infrastructure monitoring.
- **AWS Backup for RDS:** Managed backup service centralizes backup policies, retention, and cross-region copy into a single place — no custom scripts needed for RDS snapshot management.

## Cost Estimate (Approximate)

| Resource | Monthly Cost |
|---|---|
| CloudWatch Alarms (10 alarms) | ~$1.00 |
| CloudWatch Log Ingestion (10 GB/mo) | ~$5.00 |
| S3 CloudFront Logs (5 GB/mo) | ~$0.12 |
| AWS Backup (RDS, standard tier) | ~$1.00/100 GB |
| Savings Plan Coverage (after purchase) | -20% to -40% on EC2 spend |
| **Estimated Monthly Savings (rightsizing + SP)** | **$500–$3,000+ depending on current spend** |

## Cleanup

```bash
# Destroy all Terraform-managed resources
cd terraform
terraform destroy

# Disable DNSSEC before deleting hosted zone
bash scripts/dnssec-enable.sh --disable --hosted-zone-id <ZONE_ID>
```

## Author

**Nauman Munir** — Senior DevOps & Cloud Engineer
- 🔗 [LinkedIn](https://www.linkedin.com/in/nauman-munir/)
- 💼 [Upwork](https://www.upwork.com/freelancers/~01bcb291153fc784dd?mp_source=share)
- 🐙 [GitHub](https://github.com/NaumanMunir9)

---
*Available for DevOps and Cloud Engineering engagements. Open to discussing your infrastructure challenges.*
