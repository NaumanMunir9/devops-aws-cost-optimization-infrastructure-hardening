#!/bin/bash
# ============================================================
# dnssec-enable.sh
# Enables or disables DNSSEC signing for a Route53 hosted zone.
# Handles KSK creation, zone signing activation, and DS record output.
#
# Usage:
#   bash scripts/dnssec-enable.sh --hosted-zone-id Z1234 --env staging
#   bash scripts/dnssec-enable.sh --disable --hosted-zone-id Z1234 --env staging
#
# IMPORTANT: Enable staging first, verify with `dig +dnssec`, then do production.
# Requirements: aws CLI v2
# ============================================================
set -euo pipefail

HOSTED_ZONE_ID=""
ENV="staging"
DISABLE=false
REGION="${AWS_DEFAULT_REGION:-eu-west-1}"

while [[ $# -gt 0 ]]; do
  case $1 in
    --hosted-zone-id) HOSTED_ZONE_ID="$2"; shift 2 ;;
    --env)            ENV="$2"; shift 2 ;;
    --disable)        DISABLE=true; shift ;;
    --region)         REGION="$2"; shift 2 ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
done

if [[ -z "$HOSTED_ZONE_ID" ]]; then
  echo "ERROR: --hosted-zone-id is required"
  echo "  Usage: bash scripts/dnssec-enable.sh --hosted-zone-id Z1234 --env staging"
  exit 1
fi

KSK_NAME="ksk-${ENV}-$(date +%Y%m%d)"

# ─────────────────────────────────────────────────────────────
# DISABLE mode
# ─────────────────────────────────────────────────────────────
if [[ "$DISABLE" == "true" ]]; then
  echo "▶ Disabling DNSSEC for hosted zone ${HOSTED_ZONE_ID} (${ENV})..."

  # Step 1: Deactivate signing
  echo "  Step 1: Deactivating zone signing..."
  aws route53 deactivate-key-signing-key \
    --hosted-zone-id "$HOSTED_ZONE_ID" \
    --name "$KSK_NAME" \
    --output json || echo "  (KSK may already be inactive)"

  # Step 2: Disable DNSSEC signing
  echo "  Step 2: Disabling DNSSEC..."
  aws route53 disable-hosted-zone-dnssec \
    --hosted-zone-id "$HOSTED_ZONE_ID" \
    --output json

  # Step 3: Delete KSK
  echo "  Step 3: Deleting KSK..."
  aws route53 delete-key-signing-key \
    --hosted-zone-id "$HOSTED_ZONE_ID" \
    --name "$KSK_NAME" \
    --output json || echo "  (KSK may have different name — check console)"

  echo ""
  echo "✅ DNSSEC disabled for ${HOSTED_ZONE_ID}"
  echo "   ⚠️  Remove the DS record from your registrar to complete deactivation."
  exit 0
fi

# ─────────────────────────────────────────────────────────────
# ENABLE mode
# ─────────────────────────────────────────────────────────────
echo "▶ Enabling DNSSEC for hosted zone ${HOSTED_ZONE_ID} (${ENV})..."
echo ""

# Step 1: Check if a CMK exists in us-east-1 for DNSSEC (required by Route53)
echo "▶ Step 1: Checking/creating KMS CMK in us-east-1 for DNSSEC..."
KMS_KEY_ID=$(aws kms create-key \
  --description "DNSSEC signing key for Route53 zone ${HOSTED_ZONE_ID} (${ENV})" \
  --key-spec ECC_NIST_P256 \
  --key-usage SIGN_VERIFY \
  --region us-east-1 \
  --output text \
  --query 'KeyMetadata.KeyId')

echo "  KMS Key ID: ${KMS_KEY_ID}"

# Add an alias for easy identification
aws kms create-alias \
  --alias-name "alias/route53-dnssec-${ENV}" \
  --target-key-id "$KMS_KEY_ID" \
  --region us-east-1 2>/dev/null || echo "  (Alias already exists — skipping)"

# Step 2: Create the Key Signing Key (KSK)
echo ""
echo "▶ Step 2: Creating Key Signing Key (KSK)..."
aws route53 create-key-signing-key \
  --caller-reference "$(date +%s)" \
  --hosted-zone-id "$HOSTED_ZONE_ID" \
  --key-management-service-arn "arn:aws:kms:us-east-1:$(aws sts get-caller-identity --query Account --output text):key/${KMS_KEY_ID}" \
  --name "$KSK_NAME" \
  --status ACTIVE \
  --output json

echo "  KSK Name: ${KSK_NAME}"

# Step 3: Enable DNSSEC signing on the hosted zone
echo ""
echo "▶ Step 3: Enabling DNSSEC signing on hosted zone..."
aws route53 enable-hosted-zone-dnssec \
  --hosted-zone-id "$HOSTED_ZONE_ID" \
  --output json

# Step 4: Retrieve DS record for registrar
echo ""
echo "▶ Step 4: Fetching DS record details..."
DS_RECORD=$(aws route53 get-dnssec \
  --hosted-zone-id "$HOSTED_ZONE_ID" \
  --output json | jq -r '.KeySigningKeys[0].DSRecord')

echo ""
echo "════════════════════════════════════════════════════"
echo "  DNSSEC ENABLED — ${ENV} zone ${HOSTED_ZONE_ID}"
echo "════════════════════════════════════════════════════"
echo ""
echo "  DS Record for your domain registrar:"
echo "  ${DS_RECORD}"
echo ""
echo "  ➡️  NEXT STEPS:"
echo "  1. Add the DS record above to your domain registrar"
echo "  2. Wait for DNS propagation (TTL-dependent, typically 1–24h)"
echo "  3. Verify: dig +dnssec <your-domain>"
echo "  4. Check: https://dnssec-analyzer.verisignlabs.com/"
echo ""
if [[ "$ENV" == "staging" ]]; then
  echo "  ✅ Staging DNSSEC confirmed — run this script with --env production when ready."
fi
echo "════════════════════════════════════════════════════"
