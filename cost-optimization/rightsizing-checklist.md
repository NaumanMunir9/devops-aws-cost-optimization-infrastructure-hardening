# EC2 Rightsizing Pre-Downsize Checklist

Use this checklist before acting on any recommendation from `scripts/rightsizing-report.sh` or AWS Compute Optimizer. Each item must be verified before changing an instance type in production.

---

## Phase 1 — Understand the Recommendation

- [ ] Record the current instance type and the recommended type
- [ ] Note the Compute Optimizer finding: `OVER_PROVISIONED` / `OPTIMIZED` / `UNDER_PROVISIONED`
- [ ] Confirm the migration risk: `Low` / `Medium` / `High` (shown in report)
- [ ] Note the projected monthly savings ($)
- [ ] Confirm the instance is EC2 (not RDS — see separate DB checklist)

---

## Phase 2 — Validate with Metrics

Review the last **14 days** of CloudWatch metrics before making any change:

- [ ] **CPU Utilization** — P99 < 40% average (not just average; check spikes)
- [ ] **Network In/Out** — No burst patterns that would saturate a smaller instance's baseline bandwidth
- [ ] **Disk read/write IOPS** — Check `DiskReadOps` + `DiskWriteOps` for I/O-bound workloads
- [ ] **Memory** — If CloudWatch agent is installed, confirm P99 memory utilization < 60%
- [ ] **Status Check** failures in last 7 days — Zero (indicates instance-level issues)

> **Shortcut:** If P99 CPU > 60% on any day in the last 14, do not downsize until the pattern is understood.

---

## Phase 3 — Application-Level Checks

- [ ] Confirm the application has no hard-coded thread pool or connection pool sizes tied to vCPU count
- [ ] Check if the application is JVM-based — heap size flags (`-Xmx`, `-Xms`) may need updating after resize
- [ ] Confirm no cron jobs or scheduled tasks use instance vCPU-based concurrency
- [ ] Review application logs for any OOM (out-of-memory) events in the last 30 days
- [ ] Check if the instance runs a database (even embedded, e.g., SQLite) — memory-sensitive

---

## Phase 4 — Test in Staging First

- [ ] Apply the resize to the **staging equivalent** of the target instance
- [ ] Run a load test at 1.5× typical peak traffic for at least 30 minutes
- [ ] Monitor response latency P99 — must stay within acceptable SLA
- [ ] Check application error rate — must not increase vs. baseline
- [ ] Verify all scheduled jobs complete within their allowed windows

---

## Phase 5 — Plan the Production Change

- [ ] Schedule the resize during the agreed maintenance window (typically 02:00–04:00 local time, low-traffic period)
- [ ] Notify stakeholders at least 24 hours in advance
- [ ] Confirm a rollback plan: know the exact command to resize back to the original type
- [ ] If the instance is in an Auto Scaling Group — update the launch template, not the instance directly
- [ ] If the instance is covered by a Savings Plan or Reserved Instance — check that the new type is still covered

---

## Phase 6 — Execute

- [ ] Stop the instance (or use EC2 modify-instance-attribute for EBS-backed instances)
- [ ] Change instance type via Console or CLI:
  ```bash
  aws ec2 modify-instance-attribute \
    --instance-id <instance-id> \
    --instance-type '{"Value": "<new-type>"}'
  ```
- [ ] Start the instance
- [ ] Verify application health endpoint returns HTTP 200 within 2 minutes
- [ ] Confirm CloudWatch alarms return to OK state

---

## Phase 7 — Post-Change Monitoring

- [ ] Monitor for 72 hours post-resize
- [ ] Set a calendar reminder to review CPU P99 at 7 days
- [ ] If P99 CPU exceeds 70% consistently → resize back up and reconsider
- [ ] Log the change: instance ID, old type, new type, date, projected savings

---

## Staging Scheduler Opportunities

The `scripts/rightsizing-report.sh` also identifies EC2 instances tagged `Environment=staging` that run 24/7. For these:

- [ ] Confirm no CI/CD pipeline requires them outside business hours
- [ ] Implement a stop/start schedule using AWS Instance Scheduler or EventBridge rules
- [ ] Typical saving: 65% reduction in running hours (16 hours off per day on weekdays + full weekends)

---

## Quick Reference — Common Downsizes

| From | To | vCPU change | Memory change | Notes |
|---|---|---|---|---|
| m5.large | m5.medium | 2 → 1 | 8 → 4 GB | Only if P99 CPU < 20% |
| m5.xlarge | m5.large | 4 → 2 | 16 → 8 GB | Validate at P99 < 30% |
| r5.large | m5.large | 2 → 2 | 16 → 8 GB | Memory-optimized → general; check heap settings |
| c5.xlarge | c5.large | 4 → 2 | 8 → 4 GB | Compute-optimized; check thread pools |
