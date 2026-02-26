# Savings Plan Strategy

## Guiding Principle: Never Commit to More Than Your Stable Baseline

Savings Plans lower your hourly compute rate in exchange for a 1- or 3-year usage commitment. The risk is overcommitment — paying for reserved capacity you never consume. This document explains the methodology implemented in `scripts/savings-plan-analyzer.sh`.

---

## Step 1 — Understand the Two SP Types

| Type | Flexibility | Best For |
|---|---|---|
| **Compute Savings Plan** | Any EC2 family, region, OS, Fargate, Lambda | Mixed or evolving workloads |
| **EC2 Instance SP** | Fixed instance family in one region | Stable, predictable single-family fleets |

**We use Compute SPs exclusively.** Even if EC2 Instance SPs show a marginally better discount (~2–4%), the flexibility of Compute SPs is worth far more when instance types or regions change over the plan's lifetime.

---

## Step 2 — Calculate the True Baseline (90-Day Trailing)

```
Stable hourly commitment = P10 of daily On-Demand compute spend ÷ 730 hours/month × 12 months
```

- Pull 90 days of daily cost data from Cost Explorer (service: EC2-Other, usage type contains `BoxUsage`)
- Use the **10th percentile** of that daily spend, not the average and especially not the peak
- Divide by the On-Demand rate for your primary instance type to get committed hours
- Run the analyzer every quarter to recalculate as the fleet changes

The script (`savings-plan-analyzer.sh`) calls `get-savings-plans-purchase-recommendation` with:
- `savings-plans-type: COMPUTE_SP`
- `term-in-years: ONE_YEAR`
- `payment-option: PARTIAL_UPFRONT`

and cross-checks the recommended hourly commitment against the 90-day P10 baseline. If the recommendation exceeds the baseline, it logs a warning and caps the suggested commitment.

---

## Step 3 — Term Selection

| Term | Use When |
|---|---|
| **1-year** | Default — workload pattern established < 12 months, team may change architecture |
| **3-year** | Only when: pattern stable > 18 months AND you have written assurance the architecture won't fundamentally change |

We default to **1-year** terms. The incremental discount from 3-year (~20% vs ~35%) is not worth locking in if there is any chance of fleet changes.

---

## Step 4 — Payment Option

| Option | Cash Flow | Discount |
|---|---|---|
| All Upfront | High upfront | Best discount |
| **Partial Upfront** | Moderate | Best balance |
| No Upfront | Zero upfront | Least discount |

We use **Partial Upfront** by default. It captures most of the discount without tying up significant capital.

---

## Step 5 — What NOT to Buy Savings Plans For

- **Burst / peak traffic capacity** — Leave burst On-Demand. SPs should cover your floor, not your ceiling.
- **Dev and staging environments** — If environments can be stopped nights/weekends, their usage is not stable. Use `scripts/rightsizing-report.sh` to find scheduling opportunities first.
- **Spot-eligible workloads** — If a workload can tolerate interruption (batch processing, CI runners), Spot Instances provide deeper savings without any commitment.
- **Short-lived experiments** — Any workload that may be decommissioned within the plan term.

---

## Step 6 — Review Cadence

| Trigger | Action |
|---|---|
| Every 90 days | Re-run `savings-plan-analyzer.sh`, review new recommendation |
| Before any fleet expansion > 20% | Pause SP purchases until new baseline is established |
| Before any fleet contraction | Check SP utilization — avoid falling below commitment level |
| New AWS account / OU | Shared SP pool applies across accounts in an Organization — check consolidated billing before purchasing at account level |

---

## Cost Explorer Queries Used

```bash
# 90-day daily compute spend
aws ce get-cost-and-usage \
  --time-period Start=$(date -d '90 days ago' '+%Y-%m-%d'),End=$(date '+%Y-%m-%d') \
  --granularity DAILY \
  --filter '{"Dimensions":{"Key":"SERVICE","Values":["Amazon Elastic Compute Cloud - Compute"]}}' \
  --metrics BlendedCost

# Savings Plan purchase recommendation
aws ce get-savings-plans-purchase-recommendation \
  --savings-plans-type COMPUTE_SP \
  --term-in-years ONE_YEAR \
  --payment-option PARTIAL_UPFRONT \
  --lookback-period-in-days SIXTY_DAYS
```

---

## Summary

> Analyze 90-day trailing usage → identify P10 stable baseline → buy Compute Savings Plans only for that baseline → leave burst as On-Demand → review quarterly → never buy 3-year unless 18+ months of proven stability.
