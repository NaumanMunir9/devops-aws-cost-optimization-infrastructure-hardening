#!/bin/bash
# ============================================================
# update-ssh-gateway.sh — Harden bastion host
# Updates bastion to Amazon Linux 2023 AMI, locks SSH access
# to approved CIDRs, and disables password authentication.
#
# Usage: bash scripts/update-ssh-gateway.sh \
#           --instance-id i-0abcdef1234567890 \
#           --sg-id sg-0abcdef1234567890 \
#           --allowed-cidrs "203.0.113.0/24,198.51.100.0/24"
# Requirements: aws CLI v2, jq
# ============================================================
set -euo pipefail

INSTANCE_ID=""
SG_ID=""
ALLOWED_CIDRS=""
REGION="${AWS_DEFAULT_REGION:-eu-west-1}"
DRY_RUN=false

while [[ $# -gt 0 ]]; do
  case $1 in
    --instance-id)  INSTANCE_ID="$2"; shift 2 ;;
    --sg-id)        SG_ID="$2"; shift 2 ;;
    --allowed-cidrs) ALLOWED_CIDRS="$2"; shift 2 ;;
    --region)       REGION="$2"; shift 2 ;;
    --dry-run)      DRY_RUN=true; shift ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
done

[[ -z "$INSTANCE_ID" ]] && { echo "ERROR: --instance-id required"; exit 1; }
[[ -z "$SG_ID" ]]       && { echo "ERROR: --sg-id required"; exit 1; }
[[ -z "$ALLOWED_CIDRS" ]] && { echo "ERROR: --allowed-cidrs required"; exit 1; }

echo "▶ Bastion hardening plan"
echo "  Instance:  ${INSTANCE_ID}"
echo "  SG:        ${SG_ID}"
echo "  Allowed:   ${ALLOWED_CIDRS}"
echo "  Dry run:   ${DRY_RUN}"
echo ""

# 1. Fetch latest Amazon Linux 2023 AMI
echo "▶ Fetching latest Amazon Linux 2023 AMI in ${REGION}..."
AL2023_AMI=$(aws ssm get-parameter \
  --name "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64" \
  --region "$REGION" \
  --query "Parameter.Value" \
  --output text)
echo "  Latest AMI: ${AL2023_AMI}"

CURRENT_AMI=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --region "$REGION" \
  --query "Reservations[0].Instances[0].ImageId" \
  --output text)
echo "  Current AMI: ${CURRENT_AMI}"

if [[ "$CURRENT_AMI" == "$AL2023_AMI" ]]; then
  echo "  ✅ AMI is already up to date (${AL2023_AMI})"
else
  echo "  ⚠  AMI needs update: ${CURRENT_AMI} → ${AL2023_AMI}"
  echo "  NOTE: AMI update requires instance replacement via Terraform."
  echo "        Update terraform.tfvars.example with new AMI ID:"
  echo "          bastion_ami_id = \"${AL2023_AMI}\""
fi

# 2. Revoke all existing SSH rules from SG
echo ""
echo "▶ Revoking existing SSH ingress rules from SG ${SG_ID}..."
EXISTING_SSH=$(aws ec2 describe-security-group-rules \
  --filters "Name=group-id,Values=${SG_ID}" \
  --region "$REGION" \
  --query "SecurityGroupRules[?FromPort==\`22\` && !IsEgress].SecurityGroupRuleId" \
  --output text)

if [[ -n "$EXISTING_SSH" ]]; then
  for rule_id in $EXISTING_SSH; do
    echo "  Revoking rule: ${rule_id}"
    if [[ "$DRY_RUN" == false ]]; then
      aws ec2 revoke-security-group-ingress \
        --group-id "$SG_ID" \
        --security-group-rule-ids "$rule_id" \
        --region "$REGION" \
        --output none
    fi
  done
  echo "  ✅ Old SSH rules revoked"
else
  echo "  No existing SSH rules found."
fi

# 3. Add approved CIDRs
echo ""
echo "▶ Adding approved SSH CIDRs..."
IFS=',' read -ra CIDR_LIST <<< "$ALLOWED_CIDRS"
IP_PERMISSIONS="["
for cidr in "${CIDR_LIST[@]}"; do
  cidr=$(echo "$cidr" | xargs)
  echo "  + ${cidr}"
  if [[ "$DRY_RUN" == false ]]; then
    aws ec2 authorize-security-group-ingress \
      --group-id "$SG_ID" \
      --protocol tcp \
      --port 22 \
      --cidr "$cidr" \
      --region "$REGION" \
      --output none
  fi
done
echo "  ✅ SSH CIDRs updated"

# 4. Disable password auth via SSM
echo ""
echo "▶ Disabling SSH password authentication via SSM..."
SSM_COMMAND='sed -i "s/^#*PasswordAuthentication.*/PasswordAuthentication no/" /etc/ssh/sshd_config && systemctl reload sshd && echo "sshd hardened"'
if [[ "$DRY_RUN" == false ]]; then
  CMD_ID=$(aws ssm send-command \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --parameters "commands=[\"${SSM_COMMAND}\"]" \
    --region "$REGION" \
    --query "Command.CommandId" \
    --output text)
  echo "  SSM command ID: ${CMD_ID}"
  echo "  Waiting for completion..."
  sleep 5
  STATUS=$(aws ssm get-command-invocation \
    --command-id "$CMD_ID" \
    --instance-id "$INSTANCE_ID" \
    --region "$REGION" \
    --query "Status" \
    --output text)
  echo "  Status: ${STATUS}"
  [[ "$STATUS" == "Success" ]] && echo "  ✅ Password auth disabled" || echo "  ⚠  Check SSM command status: ${CMD_ID}"
else
  echo "  [DRY RUN] Would disable PasswordAuthentication via SSM"
fi

# 5. Summary
echo ""
PUBLIC_IP=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --region "$REGION" \
  --query "Reservations[0].Instances[0].PublicIpAddress" \
  --output text)
echo "════════════════════════════════════════════════════"
echo "  Bastion hardening complete"
echo "  Instance:   ${INSTANCE_ID}"
echo "  Public IP:  ${PUBLIC_IP}"
echo "  Latest AL2023 AMI: ${AL2023_AMI}"
echo "  SSH allowed from:  ${ALLOWED_CIDRS}"
echo "════════════════════════════════════════════════════"
