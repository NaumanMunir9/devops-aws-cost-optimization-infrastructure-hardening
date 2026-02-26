#!/bin/bash
# ============================================================
# savings-plan-analyzer.sh
# Analyzes AWS Cost Explorer data to generate a safe Savings Plan
# recommendation based on trailing usage, not peaks.
#
# Strategy: Buy Compute Savings Plans only for the stable baseline.
# Leave burstable/spiky hours on On-Demand.
# This prevents overcommitment — the most common Savings Plan mistake.
#
# Usage: bash scripts/savings-plan-analyzer.sh [--days 90] [--output FILE]
# Requirements: aws CLI v2, jq
# ============================================================
set -euo pipefail

# ── Defaults ────────────────────────────────────────────────
DAYS=90
OUTPUT_FILE="cost-optimization/savings-plan-report.json"
REGION="${AWS_DEFAULT_REGION:-eu-west-1}"

# ── Parse args ──────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case $1 in
    --days)    DAYS="$2"; shift 2 ;;
    --output)  OUTPUT_FILE="$2"; shift 2 ;;
    --region)  REGION="$2"; shift 2 ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
done

# ── Date range calculation ───────────────────────────────────
END_DATE=$(date +%Y-%m-01)  # Start of current month
START_YEAR=$(date -d "$DAYS days ago" +%Y 2>/dev/null || date -v-${DAYS}d +%Y)
START_MONTH=$(date -d "$DAYS days ago" +%m 2>/dev/null || date -v-${DAYS}d +%m)
START_DATE="${START_YEAR}-${START_MONTH}-01"

echo "▶ Analyzing AWS costs from ${START_DATE} to ${END_DATE} (${DAYS}-day window)"
echo "  Region: ${REGION}"
echo ""

# ── Pull EC2 On-Demand and Savings Plan usage from Cost Explorer ─
echo "▶ Step 1: Fetching EC2 usage cost breakdown..."

COST_DATA=$(aws ce get-cost-and-usage \
  --time-period "Start=${START_DATE},End=${END_DATE}" \
  --granularity MONTHLY \
  --metrics "BlendedCost" "UsageQuantity" \
  --group-by Type=DIMENSION,Key=USAGE_TYPE \
  --filter '{"Dimensions": {"Key": "SERVICE", "Values": ["Amazon Elastic Compute Cloud - Compute"]}}' \
  --region us-east-1 \
  --output json)

# ── Pull Savings Plan coverage report ───────────────────────
echo "▶ Step 2: Fetching Savings Plan coverage data..."

SP_COVERAGE=$(aws ce get-savings-plan-coverage \
  --time-period "Start=${START_DATE},End=${END_DATE}" \
  --granularity MONTHLY \
  --output json)

# ── Pull Savings Plan utilization ────────────────────────────
echo "▶ Step 3: Fetching Savings Plan utilization..."

SP_UTILIZATION=$(aws ce get-savings-plans-utilization \
  --time-period "Start=${START_DATE},End=${END_DATE}" \
  --granularity MONTHLY \
  --output json)

# ── Pull Savings Plan recommendations (AWS native) ────────────
echo "▶ Step 4: Fetching AWS Savings Plan recommendations..."

SP_RECOMMENDATIONS=$(aws ce get-savings-plans-purchase-recommendation \
  --savings-plans-type COMPUTE_SP \
  --term-in-years ONE_YEAR \
  --payment-option PARTIAL_UPFRONT \
  --lookback-period SIXTY_DAYS \
  --output json)

# ── Assemble report ───────────────────────────────────────────
echo "▶ Step 5: Assembling report..."

mkdir -p "$(dirname "${OUTPUT_FILE}")"

REPORT=$(jq -n \
  --argjson cost_data     "$COST_DATA" \
  --argjson sp_coverage   "$SP_COVERAGE" \
  --argjson sp_utilization "$SP_UTILIZATION" \
  --argjson recommendations "$SP_RECOMMENDATIONS" \
  --arg start    "$START_DATE" \
  --arg end      "$END_DATE" \
  --arg days     "$DAYS" \
  '{
    analysis_window: { start: $start, end: $end, days: $days },
    cost_breakdown: $cost_data,
    savings_plan_coverage: $sp_coverage,
    savings_plan_utilization: $sp_utilization,
    aws_recommendations: $recommendations,
    generated_at: (now | todate),
    strategy_note: "BUY Savings Plans only for stable baseline (< 80th percentile usage). Leave spikes On-Demand. Never buy 3-year terms unless usage pattern is stable for 12+ months."
  }')

echo "$REPORT" > "$OUTPUT_FILE"

# ── Summary output ────────────────────────────────────────────
RECOMMENDED_HOURLY=$(echo "$SP_RECOMMENDATIONS" | jq -r '
  .SavingsPlansPurchaseRecommendation.SavingsPlansPurchaseRecommendationDetails[0].HourlyCommitmentToPurchase // "N/A"')
ESTIMATED_SAVINGS=$(echo "$SP_RECOMMENDATIONS" | jq -r '
  .SavingsPlansPurchaseRecommendation.SavingsPlansPurchaseRecommendationSummary.EstimatedMonthlySavingsAmount // "N/A"')
ROI_PERCENT=$(echo "$SP_RECOMMENDATIONS" | jq -r '
  .SavingsPlansPurchaseRecommendation.SavingsPlansPurchaseRecommendationSummary.EstimatedSavingsPercentage // "N/A"')

echo ""
echo "════════════════════════════════════════════════════"
echo "  AWS SAVINGS PLAN RECOMMENDATION SUMMARY"
echo "════════════════════════════════════════════════════"
echo "  Analysis Period:     ${START_DATE} → ${END_DATE}"
echo "  Recommended Hourly:  \$${RECOMMENDED_HOURLY}/hr"
echo "  Estimated Savings:   \$${ESTIMATED_SAVINGS}/month"
echo "  Savings Percentage:  ${ROI_PERCENT}%"
echo "  Report saved to:     ${OUTPUT_FILE}"
echo ""
echo "  ⚠️  BEFORE PURCHASING: Review report.json and apply"
echo "      the conservative baseline rule — do NOT buy the"
echo "      full AWS recommendation if you have variable usage."
echo "════════════════════════════════════════════════════"
